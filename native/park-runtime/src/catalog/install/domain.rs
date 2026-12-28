//! A reversible, local change to a site's primary host. Update provenance, the
//! source key and all unrelated origins (in particular media CDNs) stay intact.
use super::*;
use crate::SourceState;
use std::path::Path;
use url::Url;

fn valid_host(host: &str) -> bool {
    host.len() <= 253
        && host.split('.').all(|s| {
            !s.is_empty()
                && s.len() <= 63
                && !s.starts_with('-')
                && !s.ends_with('-')
                && s.bytes()
                    .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
        })
        && !matches!(
            host.rsplit('.').next(),
            Some("internal" | "lan" | "home" | "onion" | "local" | "localhost" | "arpa")
        )
        && Url::parse(&format!("https://{host}/"))
            .is_ok_and(|u| park_net::public_https(&u) && u.host_str() == Some(host))
        && domains(&json!({"domains":[host]})) == [host]
}

// Match host literals and HTTPS authorities, never a suffix of another name,
// a query value or arbitrary text. Handle escaped hostnames in link patterns.
fn substitute(script: &str, old: &str, new: &str) -> String {
    let mut result = String::with_capacity(script.len());
    let mut start = 0;
    for (pos, _) in script.match_indices(old) {
        let left = &script[..pos];
        let end = pos + old.len();
        let right = &script[end..];
        let quote = |v: char| matches!(v, '\'' | '"' | '\x60');
        let standalone = left.ends_with(quote) && right.starts_with(quote);
        let address = (left.ends_with("https://")
            || left.ends_with("http://")
            || left.ends_with("'//")
            || left.ends_with("\"//"))
            && (right.starts_with(quote)
                || right.starts_with('/')
                || right.starts_with('?')
                || right.starts_with('$'));
        let pattern = old.contains('\\')
            && (left.ends_with(quote) || left.ends_with('^') || left.ends_with(r"\/\/"))
            && (right.starts_with('/')
                || right.starts_with(r"\/")
                || right.starts_with(quote)
                || right.starts_with('$'));
        if standalone || address || pattern {
            result.push_str(&script[start..pos]);
            result.push_str(new);
            start = end;
        }
    }
    result.push_str(&script[start..]);
    result
}

fn rewrite(script: &str, from: &str, to: &str) -> String {
    let mut next = substitute(script, from, to);
    for dot in [r"\.", r"\\."] {
        next = substitute(&next, &from.replace('.', dot), &to.replace('.', dot));
    }
    next
}

fn home(manifest: &Value) -> Result<Url, Error> {
    let url = Url::parse(manifest["homepage"].as_str().ok_or(Error::Unsupported)?)
        .map_err(|_| Error::Config)?;
    if !park_net::public_https(&url) || !valid_host(url.host_str().ok_or(Error::Config)?) {
        return Err(Error::Unsupported);
    }
    Ok(url)
}

impl SourceCatalog {
    pub fn preview_domain(
        &self,
        expected: &Value,
        host: &str,
        api: u64,
        app: &str,
        call: Invocation,
    ) -> Result<PluginPreview, Error> {
        let key = expected["key"].as_str().ok_or(Error::Config)?;
        let digest = expected["sha256"]
            .as_str()
            .filter(|x| x.len() == 64)
            .ok_or(Error::Config)?;
        if !valid_host(host) {
            return Err(Error::Config);
        }
        let (script, old) = {
            let _lock = self.lock(false, &call)?;
            let entry = self
                .registered()?
                .into_iter()
                .find(|entry| entry.key == key && entry.sha256 == digest)
                .ok_or(Error::Config)?;
            let script = read_script(&self.root, key, digest)?;
            let (old, _) = self.inspect_script_cached(&entry, &script, call.clone())?;
            (script, old)
        };
        let mut url = home(&old)?;
        let current = url.host_str().ok_or(Error::Config)?.to_owned();
        let mut scope = domains(&old);
        let Some(slot) = scope.iter_mut().find(|d| **d == current) else {
            return Err(Error::Unsupported);
        };
        *slot = host.to_owned();
        scope.sort();
        if host == current || scope.windows(2).any(|w| w[0] == w[1]) {
            return Err(Error::Config);
        }
        let original = &expected["domainOverride"];
        let default = original["base"].as_str().unwrap_or(&current);
        let base_sha = original["digest"].as_str().unwrap_or(digest);
        if !valid_host(default) {
            return Err(Error::Config);
        }
        let text = rewrite(&script, &current, host);
        // Ambiguous substitutions are rejected, including when a different
        // service in this script already uses the proposed hostname.
        if text == script
            || rewrite(&text, host, &current) != script
            || format!(
                "{:x}",
                Sha256::digest(rewrite(&text, host, default).as_bytes())
            ) != base_sha
        {
            return Err(Error::Unsupported);
        }
        url.set_host(Some(host)).map_err(|_| Error::Config)?;
        let mut preview = self.preview(text.into_bytes(), String::new(), None, api, app, call)?;
        if preview.existing.as_ref() != Some(expected)
            || preview.manifest["key"] != key
            || preview.manifest["version"] != old["version"]
            || home(&preview.manifest)? != url
            || domains(&preview.manifest) != scope
        {
            return Err(Error::Unsupported);
        }
        preview.domain_change = Some(if host == default {
            Value::Null
        } else {
            json!({"base":default,"digest":base_sha,"host":host})
        });
        Ok(preview)
    }
}

// Start with a fresh cookie partition and no private data. Only ordinary
// enumerated display preferences and switches can follow the site.
pub(super) fn stage_public_options(
    dir: &Path,
    key: &str,
    prior: &Value,
    manifest: &Value,
    call: &Invocation,
) -> Result<Value, Error> {
    let mut state = SourceState::open(dir, key)?;
    for option in manifest["settings"].as_array().into_iter().flatten() {
        let Some(name) = option["key"].as_str() else {
            continue;
        };
        if option["secret"] == true || name == "managedAccount" {
            continue;
        }
        let v = &prior["settings"][name];
        if (option["type"] == "switch" && v.is_boolean())
            || (option["type"] == "select"
                && !v.is_null()
                && option["values"]
                    .as_array()
                    .is_some_and(|list| list.iter().any(|p| p["value"] == *v)))
        {
            state.set_option(name, v.clone(), call)?;
        }
    }
    Ok(state.snapshot().clone())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;
    fn call() -> Invocation {
        Invocation::new(Duration::from_secs(15))
    }

    #[test]
    fn reject_unsafe_or_ambiguous_hosts() {
        assert!(valid_host("new-2.example.com"));
        for h in [
            "",
            "http://x.net",
            "ex.test:443",
            "127.0.0.1",
            "0x7f000001",
            "[::1]",
            "x.localhost",
            "example.com/path",
            "x.lan",
            "x.local",
            "user@a.net",
            "a..net",
            ".example.com",
            "x.com.",
            "x.com%00",
            "a.com\n",
            "*.example.com",
            "com",
            "co.uk",
            "a.com';alert(1)//",
        ] {
            assert!(!valid_host(h), "{h}");
        }
        let s = r#"['https://example.org/', 'https://cdn.example.org/', 'example.org', 'example\\.org/test', 'example.org.evil.com', 'https://example.org.evil.com/']"#;
        let next = rewrite(s, "example.org", "new.example.com");
        assert!(next.contains("https://cdn.example.org/"));
        assert!(next.contains("https://example.org.evil.com/"));
        assert!(next.contains(r"new\\.example\\.com/test"));
        assert_eq!(rewrite(&next, "new.example.com", "example.org"), s);
    }

    #[test]
    fn journaled_switch_invalidates_old_identity_and_restores_exact_script() {
        park_storage::privacy::install(vec![7; 32]).unwrap();
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path();
        let code = r#"Park.register({
            key:'domainfixture',name:'Domain fixture',version:'0.1.0',minAppVersion:'0.10.0',
            homepage:'https://demo.example.com/ko/',domains:['demo.example.com','media.example.org'],
            imageHeaders:{Referer:'https://demo.example.com/'}, BASE:'https://demo.example.com',
            feeds:[{key:'recent',label:'Recent'}],
            async feed(){return {items:[{id:'1',title:this.BASE}],page:1,hasNext:false};}
        });"#;
        fs::create_dir(root.join("sources")).unwrap();
        fs::write(root.join("sources/domainfixture.js"), code).unwrap();
        let row = json!({"key":"domainfixture","version":"0.1.0","order":7,"enabled":true,"origin":"url",
           "url":"https://repo.example.org/x.js","sha256":format!("{:x}",Sha256::digest(code.as_bytes()))});
        fs::write(
            root.join("sources.json"),
            json!({"sources":[row],"removedOfficial":[]}).to_string(),
        )
        .unwrap();
        let catalog = SourceCatalog::new(
            root,
            String::new(),
            Arc::new(Sessions::new(root)),
            Arc::new(Transport::new(None, Transport::public_roots()).unwrap()),
        );
        let mut state = SourceState::open(root, "domainfixture").unwrap();
        state
            .persist(json!({"session":"fixture"}), &call())
            .unwrap();
        state
            .set_option(
                "siteRequestHeaders",
                json!(r#"{"X-Sample":"test"}"#),
                &call(),
            )
            .unwrap();
        let proposal = catalog
            .preview_domain(&row, "next.example.net", 2, "0.17.1", call())
            .unwrap();
        assert_eq!(
            proposal.manifest["homepage"],
            "https://next.example.net/ko/"
        );
        assert_eq!(
            proposal.manifest["imageHeaders"]["Referer"],
            "https://next.example.net/"
        );
        assert_eq!(proposal.manifest["domains"][1], "media.example.org");
        assert!(catalog
            .preview_domain(&row, "media.example.org", 2, "0.17.1", call())
            .is_err());
        assert_eq!(
            fs::read_to_string(root.join("sources/domainfixture.js")).unwrap(),
            code
        );
        catalog.install(&proposal, "domain", None, call()).unwrap();
        assert!(catalog.install(&proposal, "domain", None, call()).is_err());
        let changed = catalog.management(&call()).unwrap()["sources"][0].clone();
        assert_eq!(changed["origin"], "url");
        assert_eq!(changed["url"], row["url"]);
        assert_eq!(changed["domainOverride"]["base"], "demo.example.com");
        let state = SourceState::open(root, "domainfixture").unwrap();
        assert!(state.snapshot()["settings"]["siteRequestHeaders"].is_null());
        assert!(state.snapshot()["data"]["session"].is_null());
        let (_, response) = catalog
            .invoke(
                "domainfixture",
                "feed",
                &[json!("recent"), json!({})],
                call(),
            )
            .unwrap();
        assert_eq!(
            response["value"]["items"][0]["title"], "https://next.example.net",
            "{response}"
        );
        let reset = catalog
            .preview_domain(&changed, "demo.example.com", 2, "0.17.1", call())
            .unwrap();
        catalog.install(&reset, "domain", None, call()).unwrap();
        let restored = catalog.management(&call()).unwrap()["sources"][0].clone();
        assert!(restored["domainOverride"].is_null());
        assert_eq!(restored["sha256"], row["sha256"]);
        assert_eq!(
            fs::read_to_string(root.join("sources/domainfixture.js")).unwrap(),
            code
        );
    }

    #[test]
    fn bundled_hosts_round_trip_without_fetching_remote_content() {
        park_storage::privacy::install(vec![7; 32]).unwrap();
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path();
        fs::create_dir(root.join("sources")).unwrap();
        let catalog = SourceCatalog::new(
            root,
            String::new(),
            Arc::new(Sessions::new(root)),
            Arc::new(Transport::new(None, Transport::public_roots()).unwrap()),
        );
        for key in ["ydc", "yas", "av123", "missav", "hitomi"] {
            let code = fs::read(format!("../../assets/sources/{key}.js")).unwrap();
            let original =
                SourceRuntime::inspect(key, std::str::from_utf8(&code).unwrap(), "", call())
                    .unwrap();
            let url = home(&original).unwrap();
            let row = json!({"key":key,"version":original["version"],"origin":"builtin","enabled":true,
                "sha256":format!("{:x}",Sha256::digest(&code))});
            fs::write(root.join("sources").join(format!("{key}.js")), &code).unwrap();
            fs::write(
                root.join("sources.json"),
                json!({"sources":[row],"removedOfficial":[]}).to_string(),
            )
            .unwrap();
            let target = "preview.example.net";
            let preview = catalog
                .preview_domain(&row, target, 2, "0.17.1", call())
                .unwrap_or_else(|e| panic!("{key}: {e:?}"));
            assert_eq!(home(&preview.manifest).unwrap().host_str(), Some(target));
            assert_eq!(original["version"], preview.manifest["version"]);
            if key == "ydc" {
                assert_eq!(
                    preview.manifest["media"]["origin"],
                    "https://preview.example.net"
                );
                assert!(preview.code.contains("BASE: 'https://preview.example.net'"));
                assert!(preview.code.contains("defaultPlayerHost = 'ydplay3.b-cdn.net'"));
            }
            if key == "yas" {
                assert!(preview.code.contains("BASE: 'https://preview.example.net'"));
            }
            catalog.install(&preview, "domain", None, call()).unwrap();
            let new = catalog.management(&call()).unwrap()["sources"][0].clone();
            let restore = catalog
                .preview_domain(&new, url.host_str().unwrap(), 2, "0.17.1", call())
                .unwrap();
            assert_eq!(restore.code.as_bytes(), code);
        }
    }
}

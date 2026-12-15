// Public list and search indexes are big-endian. Read only the needed ranges.
// galleryinfo and gg.js are data inputs, never executable plugin code.
(() => {
  const site = 'https://hitomi.la';
  const cdn = 'gold-usergeneratedcontent.net';
  const data = 'https://ltn.' + cdn + '/';
  const pageSize = 16;
  const headers = { Referer: site + '/' };
  const languages = [
    { value: 'all', label: '全部' },
    { value: 'korean', label: '韩语' },
    { value: 'japanese', label: '日文' },
    { value: 'english', label: '英文' },
    { value: 'chinese', label: '中文' },
  ];
  const language = { key: 'language', label: '语言', default: 'korean', values: languages };
  const periods = [
    { value: 'today', label: '今日' },
    { value: 'week', label: '本周' },
    { value: 'month', label: '本月' },
  ];
  const description = '支持热门榜、最新作品、关键词搜索和语言筛选';
  const idPattern = /^[1-9]\d{0,8}$/;
  const hashPattern = /^[0-9a-f]{64}$/;
  const link = /^\/(?:(?:galleries|reader)\/|(?:doujinshi|manga|cg|imageset)\/[^/]+-)([1-9]\d{0,8})\.html$/;
  const galleries = Park.utils.lruMap(32);
  const nodes = Park.utils.lruMap(48);
  let routing, indexVersion;

  function check(ok) {
    if (!ok) throw Park.error('PARSE', '站点返回了无效结果');
  }

  function validId(id) {
    const value = String(id);
    if (!idPattern.test(value)) throw Park.error('NOT_FOUND', '作品编号无效');
    return value;
  }

  function linkId(input) {
    try {
      const url = new URL(input);
      if (url.origin !== site || url.username || url.password) return null;
      return link.exec(url.pathname)?.[1] || null;
    } catch (_) { return null; }
  }

  function thumbnail(hash) {
    check(hashPattern.test(hash));
    return 'https://tn.' + cdn + '/webpbigtn/' + hash.slice(-1) + '/' + hash.slice(-3, -1) + '/' + hash + '.webp';
  }

  function asIds(view, start = 0) {
    check(view.byteLength >= start && (view.byteLength - start) % 4 === 0);
    const ids = new Uint32Array((view.byteLength - start) / 4);
    for (let i = 0; i < ids.length; i++) ids[i] = view.getUint32(start + 4 * i);
    return ids;
  }

  async function binary(http, path, start, length, optional = false) {
    const range = length !== undefined;
    if (range) check(Number.isSafeInteger(start + length) && start >= 0 && length > 0 && length <= 8 * 1024 * 1024);
    const response = await http.get(data + path, {
      responseType: 'base64',
      headers: range ? { ...headers, Range: 'bytes=' + start + '-' + (start + length - 1) } : headers,
    });
    if (optional && (response.status === 404 || response.status === 416)) return null;
    if (!response.ok) throw Park.error('HTTP', 'HTTP {status}', { status: response.status, params: {status: response.status} });
    check(response.body.length <= 12 * 1024 * 1024);
    const raw = atob(response.body);
    const bytes = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
    let total = bytes.length;
    if (range) {
      const match = /^bytes (\d+)-(\d+)\/(\d+)$/i.exec(response.headers['content-range'] || '');
      check(response.status === 206 && match && Number(match[1]) === start);
      total = Number(match[3]);
      check(Number.isSafeInteger(total) && Number(match[2]) === start + bytes.length - 1 &&
            bytes.length === Math.min(length, total - start));
    } else check(response.status === 200);
    return { view: new DataView(bytes.buffer), total };
  }

  function address(view, pos) {
    const offset = view.getUint32(pos) * 4294967296 + view.getUint32(pos + 4);
    check(Number.isSafeInteger(offset));
    return offset;
  }

  // Each search node stores sorted four-byte SHA-256 prefixes, data spans
  // and a child pointer for each gap between keys.
  async function keywordIds(http, word) {
    if (!indexVersion || indexVersion.expires <= Date.now()) {
      const version = (await http.text(data + 'galleriesindex/version', {headers})).trim();
      check(/^\d{1,16}$/.test(version));
      indexVersion = {version, expires: Date.now() + 60000};
    }
    const prefix = 'galleriesindex/galleries.' + indexVersion.version;
    const key = parseInt((await Park.crypto.sha256Hex(word)).slice(0, 8), 16);
    let offset = 0;
    for (let depth = 0; depth < 12; depth++) {
      const cacheKey = prefix + ':' + offset;
      let node = nodes.get(cacheKey);
      if (!node) {
        node = (await binary(http, prefix + '.index', offset, 464)).view;
        nodes.set(cacheKey, node);
      }
      check(node.byteLength >= 8);
      const n = node.getUint32(0);
      const records = 8 + n * 8;
      const children = records + n * 12;
      check(n <= 16 && children + (n + 1) * 8 <= node.byteLength && node.getUint32(records - 4) === n);
      let i = 0;
      while (i < n) {
        check(node.getUint32(4 + 8 * i) === 4);
        const current = node.getUint32(8 + 8 * i);
        if (current === key) {
          const pos = records + i * 12;
          const size = node.getUint32(pos + 8);
          const block = await binary(http, prefix + '.data', address(node, pos), size);
          check(block.view.byteLength === size && size >= 4 && block.view.getUint32(0) * 4 + 4 === size);
          return asIds(block.view, 4);
        }
        if (current > key) break;
        i++;
      }
      offset = address(node, children + 8 * i);
      if (!offset) return [];
    }
    throw Park.error('PARSE', '站点返回了无效结果');
  }

  function languageOf(value, fallback) {
    return languages.some(item => item.value === value) ? value : fallback;
  }

  const namespaces = new Set(['artist', 'group', 'series', 'character', 'type', 'tag', 'male', 'female']);
  const recentTags = new Map();
  const searches = Park.utils.lruMap(4);
  function tagTerm(field, name) {
    if (!namespaces.has(field) || typeof name !== 'string' || !name.trim() ||
        /[\x00-\x1f"\\]/.test(name)) return null;
    return field + ':' + name.trim().replace(/\s+/g, '_');
  }

  function tokenize(query) {
    const parts = query.toLowerCase().match(/(?:[a-z]+:)?"[^"]*"|[^\s]+/g) || [];
    return parts.map(part => part.replace(/^([a-z]+:)?"(.*)"$/, '$1$2').replace(/_/g, ' '));
  }

  // Hitomi uses underscores for spaces within a tag. Preserve previous terms
  // when the user adds another suggestion with the search bar's + button.
  async function suggest(http, input) {
    const query = String(input || '').trimStart();
    const last = /(?:^|\s)([^\s]+)$/.exec(query);
    if (!last) return [];
    const token = last[1].toLowerCase(), pos = token.indexOf(':');
    const field = pos < 0 ? 'global' : token.slice(0, pos);
    if (field !== 'global' && !namespaces.has(field) && field !== 'language') return [];
    const text = token.slice(pos + 1).replace(/_/g, ' ').replace(/^"/, '');
    if (!text || text.length > 64 || /["\\\x00-\x1f]/.test(text)) return [];
    const previous = query.slice(0, query.length - last[1].length);
    const used = new Set(tokenize(previous));
    const results = new Map();
    function add(name, ns, count) {
      const term = ns === 'language' && languageOf(name) ? 'language:' + name : tagTerm(ns, name);
      if (!term || results.has(term) || used.has(term.toLowerCase().replace(/_/g, ' '))) return;
      results.set(term, {keyword:previous + term, appendable:true, label:ns + ':' + name,
        subtitle:Number(count) > 0 ? String(count) : ''});
    }
    if (field === 'language') {
      for (const lang of languages) if (lang.value.startsWith(text)) add(lang.value, 'language');
    } else {
      const path = Array.from(text, c => c === ' ' ? '_' : c === '/' ? 'slash' : c === '.' ? 'dot' : encodeURIComponent(c)).join('/');
      try {
        const response = await http.get('https://tagindex.hitomi.la/' + field + '/' + path + '.json', {headers});
        if (response.ok) {
          const rows = response.json();
          if (Array.isArray(rows)) {
            for (const row of rows) if (Array.isArray(row) && (field === 'global' || field === row[2])) add(row[0], row[2], row[1]);
          }
        }
      } catch (e) {
        if (e.code === 'CANCELLED') throw e;
      }
      for (const {name, prefix} of recentTags.values()) {
        if ((field === 'global' || field === prefix) && name.toLowerCase().includes(text)) add(name, prefix);
      }
    }
    return Array.from(results.values()).slice(0, 15);
  }

  function filterPath(term, lang) {
    const pos = term.indexOf(':');
    const field = term.slice(0, pos);
    if (pos < 1 || !namespaces.has(field)) return null;
    const name = term.slice(pos + 1).replace(/[/#]/g, '').trim();
    check(name.length > 0);
    const gender = field === 'male' || field === 'female';
    return (gender ? 'tag' : field) + '/' + (gender ? field + ':' : '') +
      encodeURIComponent(name) + '-' + lang + '.nozomi';
  }

  async function intersect(http, words, lang) {
    const key = JSON.stringify([lang, words]);
    const cached = searches.get(key);
    if (cached && cached.expires > Date.now()) return cached.ids;
    // Read the first index in its original ranking. For each later index only
    // keep matches for the surviving IDs, not a Set of the entire catalogue.
    let ids;
    function narrow(list) {
      if (!ids) {
        ids = Array.from(list);
        return;
      }
      const remaining = new Set(ids);
      for (const id of list) remaining.delete(id);
      ids = ids.filter(id => !remaining.has(id));
    }
    let languageApplied = false;
    for (const word of words) {
      const path = filterPath(word, lang);
      if (path) {
        languageApplied = true;
        const result = await binary(http, path, undefined, undefined, true);
        if (!result) return [];
        narrow(asIds(result.view));
      } else {
        narrow(await keywordIds(http, word));
      }
      if (!ids.length) return [];
    }
    if (lang !== 'all' && !languageApplied) {
      narrow(asIds((await binary(http, 'index-' + lang + '.nozomi')).view));
    }
    if (ids.length < 100000) searches.set(key, {ids, expires:Date.now() + 60000});
    return ids;
  }

  async function slice(http, path, page, optional) {
    const start = (page - 1) * pageSize * 4;
    const result = await binary(http, path, start, pageSize * 4, optional);
    if (!result) return { ids: [], total: 0 };
    check(result.total % 4 === 0);
    return { ids: asIds(result.view), total: result.total / 4 };
  }

  async function gallery(http, value) {
    const id = validId(value);
    const cached = galleries.get(id);
    if (cached && cached.expires > Date.now()) return cached.item;
    const source = await http.text(data + 'galleries/' + id + '.js', {headers});
    const match = /^\s*var\s+galleryinfo\s*=\s*(\{[\s\S]*\})\s*;?\s*$/.exec(source);
    check(match);
    let g;
    try { g = JSON.parse(match[1]); } catch (_) { check(false); }
    check(String(g.id) === id && typeof g.title === 'string');
    if (Number(g.blocked) || g.video || g.type === 'anime') {
      throw Park.error('NOT_FOUND', '内容不存在或已被删除');
    }
    check(Array.isArray(g.files) && g.files.length && g.files.every(f =>
      hashPattern.test(f.hash) && Number(f.width) > 0 && Number(f.height) > 0));
    galleries.set(id, {item: g, expires: Date.now() + 300000});
    return g;
  }

  function groups(g) {
    const result = [];
    for (const [field, key, label, namespace] of [
      ['artists', 'artist', '作者', 'artist'], ['groups', 'group', '社团', 'group'],
      ['parodys', 'parody', '原作', 'series'], ['characters', 'character', '角色', 'character'],
      ['tags', 'tag', '标签', 'tag'],
    ]) {
      const tags = [];
      for (const entry of g[field] || []) {
        const name = entry[key];
        if (!name) continue;
        const prefix = key !== 'tag' ? namespace : Number(entry.female) ? 'female' : Number(entry.male) ? 'male' : 'tag';
        const term = tagTerm(prefix, name);
        if (!term) continue;
        tags.push({name, keyword: term, searchTerm: term});
        recentTags.set(term, {name, prefix});
        if (recentTags.size > 512) recentTags.delete(recentTags.keys().next().value);
      }
      if (tags.length) result.push({namespace, label, tags});
    }
    return result;
  }

  function summary(g) {
    const first = g.files[0];
    const authors = [...(g.artists || []).map(a => a.artist), ...(g.groups || []).map(a => a.group)].filter(Boolean);
    return {
      id: String(g.id), title: g.title, subtitle: authors.join(' · '), authors,
      cover: thumbnail(first.hash), coverAspect: Number(first.width) / Number(first.height),
      pages: g.files.length, language: g.language_localname || g.language || '',
      category: g.type, uploaded: String(g.date || '').slice(0, 10), tags: groups(g),
    };
  }

  async function listing(http, ids, page, total) {
    const items = await Park.utils.mapLimit(Array.from(ids), 4, async id => {
      try { return summary(await gallery(http, id)); }
      catch (error) { if (error.code === 'NOT_FOUND') return null; throw error; }
    });
    return {items: items.filter(Boolean), page, total, totalPages: Math.ceil(total / pageSize), hasNext: page * pageSize < total};
  }

  // Directory and shard data rotate independently of the chapter. Parse their
  // numeric values at read time without loading any third-party script.
  async function imageRoute(http, hash, retry) {
    if (retry || !routing || routing.expires <= Date.now()) {
      const source = await http.text(data + 'gg.js', {headers});
      const base = /\bb:\s*['"](\d{1,16})\/['"]/.exec(source);
      const initial = /var\s+o\s*=\s*([01])\s*;/.exec(source);
      const alternate = /o\s*=\s*([01])\s*;\s*break/.exec(source);
      const nodes = new Set(Array.from(source.matchAll(/\bcase\s+(\d+)\s*:/g), m => Number(m[1])));
      check(base && initial && alternate && initial[1] !== alternate[1] && nodes.size > 0 &&
            nodes.size <= 4096 && [...nodes].every(n => n < 4096));
      routing = {base: base[1], defaultShard: Number(initial[1]), nodes, expires: Date.now() + 120000};
    }
    const bucket = parseInt(hash.slice(-1) + hash.slice(-3, -1), 16);
    const shard = 1 + (routing.defaultShard ^ Number(routing.nodes.has(bucket)));
    return 'https://w' + shard + '.' + cdn + '/' + routing.base + '/' + bucket + '/' + hash + '.webp';
  }

  Park.register({
    key: 'hitomi', name: 'Hitomi.la', version: '0.1.0', minAppVersion: '0.15.6',
    type: 'comic', category: 'doujin', color: '#5A539C', language: 'multi',
    description, homepage: site, domains: ['hitomi.la', 'ltn.' + cdn],
    network: {mode: 'native', headers, vpnHint: true}, imageHeaders: headers,
    i18n: {
      'zh-Hant': {[description]: '支援熱門榜、最新作品、關鍵字搜尋和語言篩選'},
      ko: {[description]: '인기순과 최신순으로 둘러보고 키워드와 언어로 작품을 찾을 수 있습니다.'},
      ja: {[description]: '人気順、新着順、キーワード検索、言語の絞り込みに対応'},
      en: {[description]: 'Browse popular and recent works, search by keyword and filter by language.'},
      es: {[description]: 'Explora obras populares y recientes, busca por palabra clave y filtra por idioma.'},
      ru: {[description]: 'Популярные работы и новинки, поиск по ключевым словам и фильтр по языку.'},
      ar: {[description]: 'تصفح الأعمال الرائجة والحديثة وابحث بالكلمات المفتاحية وصفّ النتائج حسب اللغة.'},
    },
    idPattern: idPattern.source, idExample: '100002',
    linkPatterns: ['hitomi\\.la/(?:galleries/|reader/|(?:doujinshi|manga|cg|imageset)/[^/]+-)([1-9]\\d{0,8})\\.html'],
    defaultFeed: 'popular',
    feeds: [
      {key: 'popular', label: '热门', options: [language, {key:'period', label:'周期', default:'week', values:periods}]},
      {key: 'latest', label: '最新', options: [language]},
    ],
    searchHint: '搜索作品名、标签或作者',
    searchFilters: [{...language, default: 'all'}],

    async feed(key, req) {
      const page = Math.max(1, Math.floor(Number(req.page) || 1));
      const lang = languageOf(req.options?.language, language.default);
      const period = periods.find(p => p.value === req.options?.period)?.value || 'week';
      const path = (key === 'popular' ? 'popular/' + period : 'index') + '-' + lang + '.nozomi';
      const { ids, total } = await slice(this.http, path, page, page > 1);
      return listing(this.http, ids, page, total);
    },

    async searchSuggestions(keyword) {
      return suggest(this.http, keyword);
    },

    async search(req) {
      const page = Math.max(1, Math.floor(Number(req.page) || 1));
      const query = String(req.keyword || '').trim();
      const direct = linkId(query) || (idPattern.test(query) ? query : null);
      if (direct) return listing(this.http, page === 1 ? [direct] : [], page, 1);
      const terms = [...new Set(tokenize(query))];
      let lang = languageOf(req.filters?.language, 'all');
      const words = terms.filter(term => {
        if (!term.startsWith('language:')) return true;
        lang = languageOf(term.slice(9), lang);
        return false;
      });
      if (!words.length || (words.length === 1 && filterPath(words[0], lang))) {
        const path = words.length ? filterPath(words[0], lang) : 'index-' + lang + '.nozomi';
        const { ids, total } = await slice(this.http, path, page, true);
        return listing(this.http, ids, page, total);
      }
      const ids = await intersect(this.http, words, lang);
      const start = (page - 1) * pageSize;
      return listing(this.http, ids.slice(start, start + pageSize), page, ids.length);
    },

    async detail(id) {
      const g = await gallery(this.http, id);
      const canonical = new URL(g.galleryurl, site);
      check(linkId(canonical.href) === String(id));
      return {...summary(g), url: canonical.href, chapters: null, thumbnails: g.files.map(f => thumbnail(f.hash))};
    },

    async chapter(id) {
      const g = await gallery(this.http, id);
      return {pages:g.files.map(f => ({token:f.hash, width:Number(f.width), height:Number(f.height)}))};
    },

    async resolveImage({token, retry}) {
      check(typeof token === 'string' && hashPattern.test(token));
      return {url: await imageRoute(this.http, token, retry), headers, cacheKey: 'hitomi:' + token};
    },

    resolveContentLink(url) {
      const id = linkId(url);
      return id ? {type:'work', id} : null;
    },
  });
})();

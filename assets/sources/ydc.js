const defaultPlayerHost = 'ydplay3.b-cdn.net';
const catalogHosts = ['yadongcon18.com', 'yadongcon19.com'];

Park.register({
  key: 'ydc',
  name: 'YDC',
  version: '0.1.13',
  minAppVersion: '0.10.0',
  type: 'video',
  category: 'jav',
  color: '#EF4444',
  description: '韩国成人视频，支持最新地址自动追踪、多维度排序与 HLS 播放',
  homepage: 'https://yadongcon18.com',
  domains: [...catalogHosts, 'xn--2q1bw0w9oa39jcnfbployh.com', 'yd-r2.com', defaultPlayerHost],
  language: 'ko',
  linkPatterns: ['yadongcon\\d*\\.com/content/(\\d+)'],
  idPattern: '^\\d+$',
  idExample: '371001',
  imageHeaders: { Referer: 'https://yadongcon18.com/' },
  network: { mode: 'native', vpnHint: true },
  media: { mode: 'native', scope: 'session', origin: 'https://yadongcon18.com' },

  defaultFeed: 'update',
  feeds: [
    { key: 'update', label: '최근영상' },
    { key: 'popular', label: '인기' },
    {
      key: 'yd-kr', label: '한국',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-cn', label: '중국',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-jp', label: '일본',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-east', label: '동양',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-west', label: '서양',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-bj', label: 'BJ',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    },
    {
      key: 'yd-etc', label: '기타',
      options: [{ key: 'sort', label: '정렬', default: 'hit', values: [
        { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
        { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
      ]}]
    }
  ],

  searchHint: '검색어를 입력하세요',
  searchFilters: [{
    key: 'sort', label: '정렬', default: 'hit', values: [
      { value: 'hit', label: '조회수' }, { value: 'day', label: '일간' }, { value: 'week', label: '주간' },
      { value: 'month', label: '월간' }, { value: 'like', label: '좋아요' }, { value: 'mark', label: '북마크' }
    ]
  }],

  GENRE_MAP: {
    'yd-kr': '한국야동',
    'yd-cn': '중국야동',
    'yd-jp': '일본야동',
    'yd-east': '동양야동',
    'yd-west': '서양야동',
    'yd-bj': 'BJ야동',
    'yd-etc': '기타야동'
  },

  PORTAL_URL: 'https://xn--2q1bw0w9oa39jcnfbployh.com/',
  BUNDLED_HOME: 'https://yadongcon18.com',

  buildUrl(base, path, params = {}) {
    const cleanBase = String(base).replace(/\/+$/, '');
    const cleanPath = path.startsWith('/') ? path : '/' + path;
    const entries = Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '');
    if (!entries.length) return cleanBase + cleanPath;
    const qs = entries
      .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(String(v))}`)
      .join('&');
    return `${cleanBase}${cleanPath}?${qs}`;
  },

  catalogOrigin(value) {
    const host = /^https:\/\/([a-z0-9.-]+)\/?$/i.exec(value)?.[1].toLowerCase();
    return catalogHosts.includes(host) ? 'https://' + host : '';
  },

  resolveBaseUrl() {
    if (this.homepage !== this.BUNDLED_HOME) return this.homepage;
    return this._announcedBase || this.catalogOrigin(this.store?.get('lastCatalogOrigin')) || this.homepage;
  },

  async siteBase() {
    if (this.homepage !== this.BUNDLED_HOME) return this.homepage;
    if (this._announcedBase) return this.resolveBaseUrl();
    if (this._announcementChecked && this._catalogSucceeded) return this.resolveBaseUrl();
    if (!this._announcementPromise) {
      const owner = this.http;
      const promise = this.announcedOrigin().then(origin => {
        if (origin) this._announcedBase = origin;
        return origin;
      });
      this._announcementPromise = { owner, promise };
    }
    const pending = this._announcementPromise;
    try {
      const origin = await pending.promise;
      this._announcementChecked = true;
      if (this._announcementPromise === pending) this._announcementPromise = null;
    } catch (error) {
      if (this._announcementPromise === pending) this._announcementPromise = null;
      if (error.code === 'CANCELLED' && pending.owner !== this.http) return this.siteBase();
      throw error;
    }
    return this.resolveBaseUrl();
  },
  async readCatalog(address, headers, timeout) {
    const requested = new URL(address);
    let target = requested;
    const matches = (url) => url.origin === requested.origin && !url.username &&
      !url.password && !url.hash && url.search === requested.search &&
      url.pathname.replace(/\/$/, '') === requested.pathname.replace(/\/$/, '');
    const seen = new Set();
    for (let hop = 0; hop < 4; hop++) {
      if (!matches(target) || seen.has(target.href)) break;
      seen.add(target.href);
      const response = await this.http.get(target.href, { headers, followRedirects: false, ...(timeout ? { timeout } : {}) });
      try {
        if (!matches(new URL(response.url || target.href))) break;
      } catch (_) { break; }
      if (![301, 302, 303, 307, 308].includes(response.status)) return response;
      const location = response.headers?.location || response.headers?.Location;
      if (!location) break;
      try { target = new URL(location, target); } catch (_) { break; }
    }
    throw Park.error('BLOCKED', '访问受限');
  },

  async announcedOrigin() {
    // A locally configured primary takes precedence over the announcement.
    if (this.homepage !== this.BUNDLED_HOME) return '';
    try {
      const response = await this.readCatalog(this.PORTAL_URL, undefined, 5000);
      if (!response.ok) return '';
      const body = String(response.body || '')
        .replace(/<!--[\s\S]*?-->|<(script|style)\b[^>]*>[\s\S]*?<\/\1\s*>/gi, ' ');
      const addresses = [];
      const noticeSeparator = /^(?:[가-힣]+)?[:：→]/;
      const relatedHost = /(?:^|[^a-z0-9-])yadongcon\d*\./i;
      const plain = body.replace(/<a\b[^>]*\shref\s*=\s*(["'])([^"']*)\1[^>]*>([\s\S]*?)<\/a>/gi,
        (_match, _quote, href, label) => {
          const linkText = label.replace(/<[^>]*>/g, ' ');
          if (/현재\s*주소로\s*바로가기/.test(linkText)) {
            addresses.push(href);
            return '\0';
          }
          if (/텔레그램|telegram|(?:다른|문의|연락|소통)\s*채널/i.test(linkText) &&
              !/(?:현재|이전|기존|과거)\s*주소/.test(linkText)) return ' ';
          // Keep a separator inside an href from being stripped as prose.
          const linkAddress = href.replace(noticeSeparator, encodeURIComponent)
            .replace(/[\s<>]/g, encodeURIComponent).replace(/[()]/g, char => char === '(' ? '%28' : '%29');
          return ' ' + label + ' ' + linkAddress + ' ';
        }).replace(/<\/(?:h[1-6]|title|p|div|li|section|article|nav|td)\s*>/gi, '\x01')
        .replace(/<[^>]*>|&nbsp;/gi, ' ');
      const labels = [...plain.matchAll(/(현재|이전|기존|과거)\s*주소|\0/g)];
      for (let i = 0; i < labels.length; i++) {
        if (labels[i][1] !== '현재') continue;
        const start = labels[i].index + labels[i][0].length;
        const segment = plain.slice(start, labels[i + 1]?.index)
          .replace(/(^|[\s\x01])([^\s\x01()]+)(\(\d{4}\.\d{1,2}\.\d{1,2}(?:\s+기준)?\))([.,!]?)(?=[\s\x01]|$)/g,
            (match, space, address, date, punctuation) =>
              /^(?:https?:\/\/)?[a-z0-9.-]+$/i.test(address.replace(noticeSeparator, ''))
                ? space + address + punctuation + ' '.repeat(date.length) : match);
        const blockEnd = segment.indexOf('\x01');
        let foundAddress = false;
        for (const match of segment.matchAll(/[^\s\x01<>"']+/g)) {
          if (match.index + match[0].length > 120) break;
          const token = match[0]
            .replace(noticeSeparator, '')
            .replace(/^\((.+)\)[.,!]?$/, '$1')
            .replace(/^\[(.+)\][.,!]?$/, '$1')
            .replace(/\([가-힣]+\)[.,!]?$/, '');
          if (!/^(?:[a-z][a-z0-9+.-]*:)?\/\/|\.[a-z]{2,}/i.test(token)) continue;
          // Unrelated hosts only count as the first address in the label's block.
          if ((foundAddress || (blockEnd !== -1 && match.index > blockEnd)) && !relatedHost.test(token)) continue;
          foundAddress = true;
          const address = token
            .replace(/^((?:https?:\/\/)?[a-z0-9.-]+\/)입니다[.!]?$/i, '$1')
            .replace(/^((?:https?:\/\/)?[a-z0-9.-]+?)[가-힣]*[.,!]*$/i, '$1');
          addresses.push(/^[a-z0-9.-]+\/?$/i.test(address) ? 'https://' + address : address);
        }
      }
      const candidates = [...new Set(addresses.map(address => this.catalogOrigin(address)))];
      return candidates.length === 1 ? candidates[0] : '';
    } catch (error) {
      if (error.code === 'CANCELLED') throw error;
      return '';
    }
  },

  async fetchApi(path, params, refererPath) {
    const startup = !this._announcementChecked || (!this._announcedBase && !this._catalogSucceeded) || !!this._announcementPromise;
    const previous = this.catalogOrigin(this.store?.get('lastCatalogOrigin')) || this.homepage;
    let base = await this.siteBase();
    const request = (origin) => this.readCatalog(this.buildUrl(origin, path, params), {
      Accept: 'application/json', Referer: origin + refererPath
    });
    let response;
    try {
      response = await request(base);
    } catch (error) {
      const reason = error.diagnostics?.reason;
      const recoverable = !String(reason || '').startsWith('TLS_') &&
        (error.code === 'TIMEOUT' || (error.code === 'NETWORK' &&
        ['DNS', 'CONNECTION', 'CONNECT_TIMEOUT', 'RECEIVE_TIMEOUT', 'SEND_TIMEOUT', 'NETWORK'].includes(reason)));
      if (startup || !recoverable) throw error;
      const candidate = await this.announcedOrigin();
      if (!candidate || candidate === base) throw error;
      this._announcedBase = candidate;
      return { response: await request(candidate), base: candidate, previous };
    }
    // The startup lookup already supplied the hint for this request.
    if (!startup && response.status >= 500 && response.status <= 599) {
      const candidate = await this.announcedOrigin();
      if (candidate && candidate !== base) {
        this._announcedBase = candidate;
        base = candidate;
        response = await request(base);
      }
    }
    return { response, base, previous };
  },

  apiData(response) {
    if (response.status === 404) throw Park.error('NOT_FOUND', '콘텐츠가 없습니다');
    if (!response.ok) throw Park.error('HTTP', '站点加载失败，请重试', { status: response.status });
    try {
      return JSON.parse(response.body);
    } catch (_) {
      throw Park.error('PARSE', '站点返回了无效结果');
    }
  },

  rememberCatalog(base, previous) {
    this._catalogSucceeded = true;
    if (this.store && (this.catalogOrigin(this.store.get('lastCatalogOrigin')) || this.homepage) === previous && base !== this.store.get('lastCatalogOrigin')) {
      this.store.set('lastCatalogOrigin', base);
    }
  },

  mapItems(rawItems, base) {
    return rawItems.filter(item => item && /^\d+$/.test(String(item.id)) &&
      typeof item.title === 'string' && item.title.trim()).map(item => {
      let cover = String(item.image || item.bannerImage || '');
      if (cover.startsWith('/')) cover = new URL(cover, base).href;
      const genreText = Array.isArray(item.genres) ? item.genres.join(', ') : '';
      return {
        id: String(item.id),
        title: String(item.title || '').trim(),
        subtitle: [genreText, item.publishedAt].filter(Boolean).join(' · '),
        cover,
        coverAspect: 16 / 9,
        duration: String(item.durationText || ''),
        imageHeaders: { Referer: base + '/' }
      };
    }).filter(x => x.id && x.title);
  },

  async listing(req, extraParams = {}, refererPath = '/update', limit = 24) {
    const page = Math.max(1, Number(req.page) || 1);
    const params = {
      page: String(page),
      limit: String(limit),
      v: 'catalog-media-3',
      ...extraParams
    };

    const { response, base, previous } = await this.fetchApi('/api/anime', params, refererPath);
    const data = this.apiData(response);
    if (!Array.isArray(data?.items)) throw Park.error('PARSE', '站点返回了无效结果');
    const rawItems = data.items;
    const items = this.mapItems(rawItems, base);
    if (!rawItems.length || items.length) this.rememberCatalog(base, previous);

    const totalPages = Number(data.pagination?.pages || data.totalPages || data.pages)
      || (rawItems.length >= limit ? page + 1 : page);

    return {
      items,
      page,
      totalPages,
      hasNext: items.length > 0 && page < totalPages
    };
  },

  async feed(key, req) {
    if (key === 'update') {
      // The updates API returns HTTP 500 for some 24-item pages.
      return this.listing(req, { sort: 'latest', scope: 'updates' }, '/update', 20);
    }
    if (key === 'popular') {
      return this.listing(req, { sort: 'hit' }, '/popular');
    }

    const genre = this.GENRE_MAP[key];
    if (!genre) throw Park.error('CONFIG', '알 수 없는 목록입니다');

    const sort = String(req.options?.sort || 'hit');
    return this.listing(req, { genre, sort }, '/' + key);
  },

  async search(req) {
    const keyword = String(req.keyword || '').trim();
    if (!keyword) return { items: [], page: 1, totalPages: 1, hasNext: false };

    const sort = String(req.filters?.sort || 'hit');
    return this.listing(req, { q: keyword, sort }, '/search/' + encodeURIComponent(keyword));
  },

  async detail(id) {
    if (!/^\d+$/.test(String(id))) throw Park.error('NOT_FOUND', '콘텐츠가 없습니다');
    const contentPath = `/content/${id}/1`;
    const { response, base, previous } = await this.fetchApi(`/api/anime/${id}`, { v: 'catalog-media-3' }, contentPath);
    let item;
    try {
      const data = this.apiData(response);
      item = data?.item || data;
    } catch (error) {
      if (error.code !== 'PARSE' && error.code !== 'NOT_FOUND' &&
          !(error.status >= 500 && error.status <= 599)) throw error;
    }
    if (typeof item?.title === 'string' && item.title.trim() &&
        (item.id == null || String(item.id) === String(id))) {
      let cover = String(item.image || item.bannerImage || '');
      if (cover.startsWith('/')) cover = new URL(cover, base).href;
      this.rememberCatalog(base, previous);
      const tags = Array.isArray(item.genres)
        ? [{ namespace: 'genre', label: '장르', tags: item.genres.map(g => ({ name: g, keyword: g })) }]
        : [];
      return {
        id: String(id),
        title: String(item.title).trim(),
        cover,
        coverAspect: 16 / 9,
        url: `${base}/content/${id}/1`,
        uploaded: item.publishedAt || '',
        duration: item.durationText || '',
        description: item.description || '',
        tags,
        qualities: [1080, 720],
        imageHeaders: { Referer: base + '/' }
      };
    }

    const res = await this.readCatalog(base + contentPath);
    if (!res.ok) throw Park.error('HTTP', '站点加载失败，请重试', { status: res.status });
    const doc = Park.html.parse(res.body || '');
    const ogTitle = doc.querySelector('meta[property="og:title"]');
    const ogImage = doc.querySelector('meta[property="og:image"]');

    const title = ogTitle?.getAttribute('content')?.trim();
    if (!title) throw Park.error('PARSE', '站点返回了无效结果');
    const cover = ogImage?.getAttribute('content') || '';

    return {
      id: String(id),
      title,
      cover: cover.startsWith('/') ? new URL(cover, base).href : cover,
      coverAspect: 16 / 9,
      url: base + contentPath,
      qualities: [1080, 720],
      imageHeaders: { Referer: base + '/' }
    };
  },

  async videos(id) {
    if (!/^\d+$/.test(String(id))) throw Park.error('CONFIG', '영상 ID가 올바르지 않습니다');

    const base = await this.siteBase();
    const watchUrl = new URL(`/content/${id}/1`, base);
    const page = await this.http.get(watchUrl.href, { headers: { Accept: 'text/html' } });
    if (!page.ok) throw Park.error('HTTP', '영상 상세 페이지를 불러오지 못했습니다', { status: page.status });

    const finalPage = new URL(page.url || watchUrl.href);
    const numberedSite = /^yadongcon\d*\.com$/;
    const officialRedirect = numberedSite.test(watchUrl.hostname) && numberedSite.test(finalPage.hostname);
    if (finalPage.protocol !== 'https:' || finalPage.username || finalPage.password || finalPage.port ||
        finalPage.pathname.replace(/\/$/, '') !== watchUrl.pathname ||
        (finalPage.origin !== watchUrl.origin && !officialRedirect)) {
      throw Park.error('BLOCKED', '영상 상세 페이지 주소를 확인할 수 없습니다');
    }

    // The watch page publishes the player host independently of the catalog domain.
    // When ydplay2 returned 403, YDAPI_HOST already advertised ydplay3.
    const doc = Park.html.parse(page.body || '');
    const hosts = new Set();
    const declaration = /(?:^|[;\r\n])\s*(?:(?:const|let|var)\s+|window\.)?YDAPI_HOST\s*=\s*(['"])([^'"\r\n]+)\1(?=\s*(?:[;\r\n]|$))/g;
    for (const script of doc.querySelectorAll('script:not([src])')) {
      for (const match of (script.textContent || '').matchAll(declaration)) hosts.add(match[2].toLowerCase());
    }
    const [playerHost = defaultPlayerHost] = hosts;
    if (hosts.size > 1 || !/^ydplay\d+\.b-cdn\.net$/.test(playerHost)) {
      throw Park.error('PARSE', '사이트가 제공한 플레이어 주소를 확인할 수 없습니다');
    }

    const knownPlayer = playerHost === defaultPlayerHost;
    const embedOrigin = `https://${playerHost}`;
    const embedUrl = `${embedOrigin}/v1/ng/player/${id}?e=3`;

    const playerRes = await this.http.get(embedUrl, {
      followRedirects: false,
      headers: knownPlayer ? { Referer: finalPage.href } : {}
    });

    if (!playerRes.ok) {
      throw Park.error('HTTP', `플레이어 로드 실패 (${playerRes.status})`, { status: playerRes.status });
    }

    const cleanHtml = String(playerRes.body || '').replace(/\\\//g, '/');
    const m3u8Match = cleanHtml.match(/https?:\/\/[^'"\s<>]+\.m3u8(?:\?[^'"\s<>]*)?/);
    const mp4Match = cleanHtml.match(/https?:\/\/[^'"\s<>]+\.mp4(?:\?[^'"\s<>]*)?/);
    const streamUrl = (m3u8Match && m3u8Match[0]) || (mp4Match && mp4Match[0]);

    if (!streamUrl) {
      throw Park.error('UNSUPPORTED', '플레이어 내부에서 직접 스트림(.m3u8/.mp4)을 찾지 못했습니다');
    }

    return [{
      url: streamUrl,
      quality: 1080,
      label: '1080P',
      format: m3u8Match ? 'hls' : 'mp4',
      preferred: true,
      headers: knownPlayer ? {
        Referer: embedOrigin + '/',
        Origin: embedOrigin
      } : {}
    }];
  }
});

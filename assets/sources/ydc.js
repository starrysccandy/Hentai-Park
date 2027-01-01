const defaultPlayerHost = 'ydplay3.b-cdn.net';

Park.register({
  key: 'ydc',
  name: 'YDC',
  version: '0.1.11',
  minAppVersion: '0.10.0',
  type: 'video',
  category: 'jav',
  color: '#EF4444',
  description: '韩国视频，支持分类浏览与播放',
  homepage: 'https://yadongcon19.com',
  domains: ['yadongcon19.com', 'yd-r2.com', defaultPlayerHost],
  language: 'ko',
  linkPatterns: ['yadongcon\\d*\\.com/content/(\\d+)'],
  idPattern: '^\\d+$',
  idExample: '371001',
  imageHeaders: { Referer: 'https://yadongcon19.com/' },
  network: { mode: 'native', vpnHint: true },
  media: { mode: 'native', scope: 'session', origin: 'https://yadongcon19.com' },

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

  BASE: 'https://yadongcon19.com',

  buildUrl(base, path, params = {}) {
    const cleanBase = String(base || 'https://yadongcon19.com').replace(/\/+$/, '');
    const cleanPath = path.startsWith('/') ? path : '/' + path;
    const entries = Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '');
    if (!entries.length) return cleanBase + cleanPath;
    const qs = entries
      .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(String(v))}`)
      .join('&');
    return `${cleanBase}${cleanPath}?${qs}`;
  },

  async readCatalog(address, headers) {
    const requested = new URL(address);
    let target = requested;
    const matches = (url) => url.origin === requested.origin && !url.username &&
      !url.password && !url.hash && url.search === requested.search &&
      url.pathname.replace(/\/$/, '') === requested.pathname.replace(/\/$/, '');
    const seen = new Set();
    for (let hop = 0; hop < 4; hop++) {
      if (!matches(target) || seen.has(target.href)) break;
      seen.add(target.href);
      const response = await this.http.get(target.href, { headers, followRedirects: false });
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

  async fetchApi(path, params = {}, refererPath = '/update') {
    const res = await this.readCatalog(this.buildUrl(this.BASE, path, params), { Accept: 'application/json', Referer: this.BASE + refererPath });
    if (res.status === 404) throw Park.error('NOT_FOUND', '콘텐츠가 없습니다');
    if (!res.ok) throw Park.error('HTTP', '站点加载失败，请重试', { status: res.status });

    try {
      return JSON.parse(res.body);
    } catch (_) {
      throw Park.error('PARSE', '站点返回了无效结果');
    }
  },

  mapItems(rawItems = []) {
    return rawItems.map(item => {
      let cover = item.image || item.bannerImage || '';
      if (cover.startsWith('/')) cover = new URL(cover, this.BASE).href;
      const genreText = Array.isArray(item.genres) ? item.genres.join(', ') : '';
      return {
        id: String(item.id),
        title: String(item.title || '').trim(),
        subtitle: [genreText, item.publishedAt].filter(Boolean).join(' · '),
        cover,
        coverAspect: 16 / 9,
        duration: String(item.durationText || ''),
        imageHeaders: { Referer: this.BASE + '/' }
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

    const data = await this.fetchApi('/api/anime', params, refererPath);
    const rawItems = Array.isArray(data.items) ? data.items : [];
    const items = this.mapItems(rawItems);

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
    const base = this.BASE;
    try {
      const data = await this.fetchApi(`/api/anime/${id}`, { v: 'catalog-media-3' }, `/content/${id}/1`);
      const item = data?.item || data;
      if (typeof item?.title === 'string' && item.title.trim() &&
          (item.id == null || String(item.id) === String(id))) {
        let cover = item.image || item.bannerImage || '';
        if (cover.startsWith('/')) cover = new URL(cover, base).href;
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
    } catch (error) {
      if (error.code !== 'PARSE' && error.code !== 'NOT_FOUND' &&
          ![500, 502, 503, 504].includes(error.status)) throw error;
    }

    const contentPath = `/content/${id}/1`;
    const res = await this.readCatalog(base + contentPath);
    if (!res.ok) throw Park.error('HTTP', '站点加载失败，请重试', {status: res.status});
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

    const watchUrl = new URL(`/content/${id}/1`, this.BASE);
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

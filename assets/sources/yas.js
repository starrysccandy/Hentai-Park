Park.register({
  key: 'yas',
  name: 'YAS',
  version: '0.1.9',
  minAppVersion: '0.10.0',
  type: 'video',
  category: 'jav',
  color: '#F59E0B',
  description: '支持多条件筛选和应用内网页播放',
  i18n: {
    'zh-Hant': {'支持多条件筛选和应用内网页播放': '支援多條件篩選和 App 內網頁播放'},
    'ja': {'支持多条件筛选和应用内网页播放': '複数条件での絞り込みとアプリ内のウェブ再生に対応'},
    'ko': {'支持多条件筛选和应用内网页播放': '여러 조건으로 필터링하고 앱 안에서 원본 웹 플레이어로 재생합니다.'},
    'en': {'支持多条件筛选和应用内网页播放': 'Filter by multiple criteria and watch in the in-app web player.'},
    'es': {'支持多条件筛选和应用内网页播放': 'Filtra por varios criterios y reproduce vídeos en el navegador de la aplicación.'},
    'ru': {'支持多条件筛选和应用内网页播放': 'Фильтры по нескольким критериям и просмотр во встроенном веб-плеере.'},
    'ar': {'支持多条件筛选和应用内网页播放': 'تصفية حسب عدة معايير وتشغيل الفيديو في مشغّل الويب داخل التطبيق.'},
  },
  homepage: 'https://yasyadong05.tv',
  domains: ['yasyadong05.tv', 'yaskorea05.tv'],
  language: 'ko',
  linkPatterns: ['yasyadong\\d*\\.tv/\\?_Action=items&items_id=(\\d+)'],
  idPattern: '^\\d+$',
  idExample: '38942',
  imageHeaders: { Referer: 'https://yasyadong05.tv/' },
  network: { mode: 'native', vpnHint: true },

  defaultFeed: 'index',
  feeds: [
    {
      key: 'index',
      label: '업데이트',
      options: [
        {
          key: 'area',
          label: '국가',
          default: '',
          values: [
            { value: '', label: '전체' },
            { value: '27', label: '한국' },
            { value: '28', label: '일본' },
            { value: '31', label: '서양' },
            { value: '29', label: '중화권' },
            { value: '30', label: '동남아' },
            { value: '40', label: 'BJ' }
          ]
        }
      ]
    },
    {
      key: 'best',
      label: '인기100',
      options: [
        {
          key: 'type',
          label: '기간',
          default: '',
          values: [
            { value: '', label: '주간' },
            { value: '1', label: '월간' }
          ]
        },
        {
          key: 'area',
          label: '국가',
          default: '',
          values: [
            { value: '', label: '전체' },
            { value: '27', label: '한국' },
            { value: '28', label: '일본' },
            { value: '31', label: '서양' },
            { value: '29', label: '중화권' },
            { value: '30', label: '동남아' },
            { value: '40', label: 'BJ' }
          ]
        }
      ]
    },
    {
      key: 'hot',
      label: '취향별',
      options: [
        {
          key: 'area',
          label: '국가',
          default: '',
          values: [
            { value: '', label: '전체' },
            { value: '27', label: '한국' },
            { value: '28', label: '일본' },
            { value: '31', label: '서양' },
            { value: '29', label: '중화권' },
            { value: '30', label: '동남아' },
            { value: '40', label: 'BJ' }
          ]
        },
        {
          key: 'stc',
          label: '취향',
          default: '',
          values: [
            { value: '', label: '전체' },
            { value: '26', label: '여캠' },
            { value: '10', label: '여친/전여친' },
            { value: '12', label: '불륜/유부녀' },
            { value: '22', label: '섹파' },
            { value: '7', label: '커플' },
            { value: '8', label: '모텔' },
            { value: '1', label: '자위' },
            { value: '2', label: '삽입' },
            { value: '23', label: '사까시' },
            { value: '9', label: '립/스마타' },
            { value: '4', label: '출장/마사지' },
            { value: '5', label: '룸살롱/노래방' },
            { value: '21', label: '코스프레' },
            { value: '24', label: '왁싱/면도' },
            { value: '3', label: '야외' },
            { value: '29', label: '야외(장소)' },
            { value: '34', label: '공공장소' },
            { value: '33', label: '욕실' },
            { value: '32', label: '차안' },
            { value: '6', label: '도촬' },
            { value: '41', label: '몰카' },
            { value: '20', label: '초대남' },
            { value: '25', label: '레즈' },
            { value: '11', label: '게이' },
            { value: '13', label: '십대' },
            { value: '14', label: '이십대' },
            { value: '15', label: '삼십대' },
            { value: '16', label: '사십대' },
            { value: '17', label: '오십대' }
          ]
        }
      ]
    },
    { key: 'area_27', label: '한국' },
    { key: 'area_28', label: '일본' },
    { key: 'area_31', label: '서양' },
    { key: 'area_29', label: '중화권' },
    { key: 'area_30', label: '동남아' },
    { key: 'area_40', label: 'BJ' }
  ],

  searchHint: '검색어를 입력하세요',

  _verification: null,

  catalogOrigin(value) {
    try {
      const url = new URL(value);
      if (url.protocol === 'https:' && !url.username && !url.password && !url.port &&
          this.domains.includes(url.hostname)) return url.origin;
    } catch (_) {}
    return '';
  },

  currentOrigin() {
    const saved = this.store?.get('lastCatalogOrigin');
    return this.catalogOrigin(saved) === saved && saved ? saved : this.homepage;
  },

  buildUrl(base, params = {}) {
    const cleanBase = String(base || this.homepage).replace(/\/+$/, '');
    const entries = Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '');
    if (!entries.length) return cleanBase + '/';
    const qs = entries
      .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(String(v))}`)
      .join('&');
    return `${cleanBase}/?${qs}`;
  },

  async ensureVfy(base, force = false) {
    const now = Date.now();
    const active = this._verification;
    if (!force && active?.base === base && now < active.until) return active.token;

    try {
      const res = await this.http.get(`${base}/drm-key?issue=1`, {
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          Referer: `${base}/`
        },
        followRedirects: false
      });
      if ([401, 403, 451].includes(res.status)) {
        throw Park.error('HTTP', `요청 오류(${res.status})`, { status: res.status });
      }
      if (res.ok && this.catalogOrigin(res.url || base) === base && res.body) {
        const token = String(res.body).trim();
        if (token && token.length < 128 && !token.includes('<')) {
          this._verification = { base, token, until: now + 10 * 60 * 1000 };
          return token;
        }
      }
    } catch (error) {
      if (error.code === 'CANCELLED' || [401, 403, 451].includes(error.status) ||
          String(error.diagnostics?.reason || '').startsWith('TLS_')) throw error;
    }

    return active?.base === base ? active.token : '';
  },

  async fetchHtml(params = {}, refererQuery = '', fallback = false) {
    const previous = this.currentOrigin();
    const base = fallback ? this.homepage : previous;
    let vfy = await this.ensureVfy(base);
    const targetUrl = this.buildUrl(base, params);
    const referer = refererQuery ? `${base}/${refererQuery}` : `${base}/`;
    const read = async (headers, address = targetUrl) => {
      const expected = new URL(address);
      let target = expected;
      const matches = (url) => this.catalogOrigin(url.href) === expected.origin &&
        url.pathname === expected.pathname && url.search === expected.search && !url.hash;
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
    };
    const withVerification = (token) => token ? { Referer: referer, Cookie: `vfy=${token}` } : { Referer: referer };
    const usable = (html) => {
      if (!html) return false;
      const doc = Park.html.parse(html);
      return params._Action === 'items'
        ? Boolean(doc.querySelector('.content-top h1'))
        : Boolean(doc.querySelector('.product-page-list'));
    };
    const restricted = (status) => [401, 403, 451].includes(status);
    let res;
    try {
      res = await read(withVerification(vfy));
    } catch (error) {
      const reason = error.diagnostics?.reason;
      if (!fallback && base !== this.homepage && !String(reason || '').startsWith('TLS_') && (error.code === 'TIMEOUT' ||
          (error.code === 'NETWORK' && ['DNS', 'CONNECTION', 'CONNECT_TIMEOUT', 'RECEIVE_TIMEOUT', 'SEND_TIMEOUT', 'NETWORK'].includes(reason)))) {
        return this.fetchHtml(params, refererQuery, true);
      }
      throw error;
    }
    if (!fallback && base !== this.homepage && res.status >= 500 && res.status <= 599) {
      return this.fetchHtml(params, refererQuery, true);
    }
    if (!restricted(res.status) && res.status !== 404 &&
        (!res.ok || !usable(String(res.body || '')))) {
      vfy = await this.ensureVfy(base, true);
      res = await read(withVerification(vfy));
    }
    if (res.status === 404) throw Park.error('NOT_FOUND', '콘텐츠가 없습니다');
    if (!res.ok) throw Park.error('HTTP', `요청 오류(${res.status})`, { status: res.status });
    const html = String(res.body || '');
    if (usable(html)) {
      // Canonical is only a hint. Confirm the candidate with a public read
      // that carries no credentials from the previous origin.
      const link = /<link[^>]+rel=["']canonical["'][^>]+href=["']([^"']+)["']/i.exec(html);
      const candidate = this.catalogOrigin(link?.[1]);
      const remember = (origin) => {
        if (this.store && this.currentOrigin() === previous && this.store.get('lastCatalogOrigin') !== origin) {
          this.store.set('lastCatalogOrigin', origin);
        }
      };
      if (candidate && candidate !== base) {
        const url = this.buildUrl(candidate, params);
        try {
          const probe = await read({ Cookie: '' }, url);
          if (probe.ok && usable(String(probe.body || ''))) {
            remember(candidate);
            return { html: String(probe.body), base: candidate };
          }
        } catch (error) { if (error.code === 'CANCELLED') throw error; }
      }
      remember(base);
    }
    return { html, base };
  },

  parseCards(html, base) {
    const doc = Park.html.parse(html || '');
    const cards = doc.querySelectorAll('.product-page-list .product-item');
    const items = [];

    cards.forEach(card => {
      const linkEl = card.querySelector('.product-item__image a');
      const imgEl = card.querySelector('.product-item__image img');
      const timeEl = card.querySelector('.usetime');
      const titleEl = card.querySelector('h6.card-title');
      const metaEls = card.querySelectorAll('.product-item__body span.product-desc-price');

      if (!linkEl || !titleEl) return;

      const href = linkEl.getAttribute('href') || '';
      const idMatch = /items_id=(\d+)/.exec(href);
      if (!idMatch) return;

      let cover = imgEl ? (imgEl.getAttribute('data-src') || imgEl.getAttribute('src') || '') : '';
      if (cover.startsWith('/')) cover = new URL(cover, base).href;

      const author = metaEls[0] ? String(metaEls[0].textContent || '').trim() : '';
      const stats = metaEls[1] ? String(metaEls[1].textContent || '').trim() : '';
      const subtitle = [author, stats].filter(Boolean).join(' · ');

      items.push({
        id: idMatch[1],
        title: String(titleEl.textContent || '').trim(),
        subtitle,
        cover,
        coverAspect: 16 / 9,
        duration: timeEl ? String(timeEl.textContent || '').trim() : '',
        imageHeaders: { Referer: base + '/' }
      });
    });

    return items;
  },

  parsePagination(html, currentPage) {
    const doc = Park.html.parse(html || '');
    let maxPage = currentPage;
    doc.querySelectorAll('.pagination a[href*="curpage="]').forEach(a => {
      const m = /curpage=(\d+)/.exec(a.getAttribute('href') || '');
      if (m) {
        const p = Number(m[1]);
        if (p > maxPage) maxPage = p;
      }
    });
    return maxPage;
  },

  async listing(req, params = {}, refererQuery = '?_Action=index') {
    const page = Math.max(1, Number(req.page) || 1);
    const { html, base } = await this.fetchHtml({ ...params, curpage: String(page) }, refererQuery);
    const items = this.parseCards(html, base);
    const parsedMax = this.parsePagination(html, page);
    const totalPages = parsedMax > page ? parsedMax : (items.length >= 20 ? page + 1 : page);

    return {
      items,
      page,
      totalPages,
      hasNext: items.length > 0 && page < totalPages
    };
  },

  async feed(key, req) {
    const optArea = String(req.options?.area || '');
    const optStc = String(req.options?.stc || '');
    const optType = String(req.options?.type || '');

    if (key === 'index') {
      return this.listing(
        req,
        { _Action: 'index', ...(optArea ? { area: optArea } : {}) },
        '?_Action=index'
      );
    }
    if (key === 'best') {
      return this.listing(
        req,
        {
          _Action: 'best',
          ...(optType ? { type: optType } : {}),
          ...(optArea ? { area: optArea } : {})
        },
        '?_Action=best'
      );
    }
    if (key === 'hot') {
      return this.listing(
        req,
        {
          _Action: 'hot',
          ...(optArea ? { area: optArea } : {}),
          ...(optStc ? { stc: optStc } : {})
        },
        '?_Action=hot'
      );
    }
    if (key.startsWith('area_')) {
      const area = key.replace('area_', '');
      return this.listing(req, { _Action: 'hot', area }, `?_Action=hot&area=${area}`);
    }
    if (key.startsWith('stc_')) {
      const stc = key.replace('stc_', '');
      return this.listing(req, { _Action: 'hot', stc }, `?_Action=hot&stc=${stc}`);
    }

    throw Park.error('CONFIG', '알 수 없는 목록입니다');
  },

  async search(req) {
    const keyword = String(req.keyword || '').trim();
    if (!keyword) return { items: [], page: 1, totalPages: 1, hasNext: false };

    return this.listing(
      req,
      { tab: '1', area: '', category: '', brand: '', keyword },
      `?tab=1&keyword=${encodeURIComponent(keyword)}`
    );
  },

  itemParams(id) {
    const value = String(id);
    if (!/^\d+$/.test(value)) throw Park.error('NOT_FOUND', '作品编号无效');
    return { _Action: 'items', items_id: value };
  },

  async detail(id) {
    const params = this.itemParams(id);
    const { html, base } = await this.fetchHtml(params, '?_Action=index');
    const doc = Park.html.parse(html);

    const titleEl = doc.querySelector('.content-top h1');
    const videoEl = doc.querySelector('video.player_3');
    let cover = videoEl ? (videoEl.getAttribute('poster') || '') : '';
    if (cover.startsWith('/')) cover = new URL(cover, base).href;

    const tagEls = doc.querySelectorAll('.content-top a[href*="stc="] span');
    const tagList = [];
    tagEls.forEach(el => {
      const name = String(el.textContent || '').trim();
      if (name) tagList.push({ name, keyword: name });
    });

    const tags = tagList.length
      ? [{ namespace: 'taste', label: '취향', tags: tagList }]
      : [];

    const infoSpans = doc.querySelectorAll('.content-top .product-desc-price, .content-top span');
    let uploaded = '';
    infoSpans.forEach(s => {
      const t = String(s.textContent || '').trim();
      if (/^\d{4}-\d{2}-\d{2}/.test(t) || /전$/.test(t)) {
        uploaded = t;
      }
    });

    return {
      id: String(id),
      title: (titleEl && String(titleEl.textContent || '').trim()) || `영상 #${id}`,
      cover,
      coverAspect: 16 / 9,
      url: this.buildUrl(base, params),
      uploaded,
      tags,
      imageHeaders: { Referer: base + '/' }
    };
  },

  // Open the full player page so the site's own scripts run in the isolated WebView.
  async webVideo(id) {
    return { url: this.buildUrl(this.currentOrigin(), this.itemParams(id)) };
  }
});

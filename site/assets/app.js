(() => {
  const schemeMeta = document.querySelector('meta[name="color-scheme"]');
  const themeBtn = document.getElementById('theme-toggle');
  const darkQuery = window.matchMedia('(prefers-color-scheme: dark)');

  function currentRenderedScheme() {
    const content = schemeMeta?.content || 'light dark';
    if (content === 'dark' || content === 'light') return content;
    return darkQuery.matches ? 'dark' : 'light';
  }

  function applyStoredScheme(value) {
    if (!schemeMeta) return;
    schemeMeta.content = value === 'light' || value === 'dark' ? value : 'light dark';
  }

  themeBtn?.addEventListener('click', () => {
    const target = currentRenderedScheme() === 'dark' ? 'light' : 'dark';
    const system = darkQuery.matches ? 'dark' : 'light';
    try {
      if (target === system) {
        localStorage.removeItem('color-scheme');
        applyStoredScheme('light dark');
      } else {
        localStorage.setItem('color-scheme', target);
        applyStoredScheme(target);
      }
    } catch {
      applyStoredScheme(target === system ? 'light dark' : target);
    }
  });

  window.addEventListener('storage', (e) => {
    if (e.key === 'color-scheme') applyStoredScheme(e.newValue);
  });

  // ── Toast ──
  const toastEl = document.getElementById('toast');
  let toastTimer = null;
  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('is-show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('is-show'), 1800);
  }

  // ── Copy SHA256 ──
  document.querySelectorAll('.sha-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const sha = btn.getAttribute('data-copy') || '';
      if (!sha) return;
      try {
        await navigator.clipboard.writeText(sha);
        showToast('已复制 SHA256 校验值');
      } catch {
        showToast('复制失败，请手动复制');
      }
    });
  });

  // ── Screenshot Showcase Tabs ──
  const tabs = Array.from(document.querySelectorAll('.seg-btn'));
  const previewImg = document.getElementById('preview-img');
  const captionTitle = document.getElementById('preview-caption-title');
  const captionDesc = document.getElementById('preview-caption-desc');

  function selectTab(btn) {
    tabs.forEach((t) => {
      const active = t === btn;
      t.classList.toggle('is-active', active);
      t.setAttribute('aria-selected', String(active));
    });
    const src = btn.dataset.src || '';
    const title = btn.dataset.title || '';
    const desc = btn.dataset.desc || '';
    if (captionTitle) captionTitle.textContent = title;
    if (captionDesc) captionDesc.textContent = desc;
    if (previewImg && src && previewImg.getAttribute('src') !== src) {
      previewImg.classList.add('is-swapping');
      const next = new Image();
      next.onload = () => {
        previewImg.src = src;
        previewImg.alt = title;
        previewImg.classList.remove('is-swapping');
      };
      next.onerror = () => previewImg.classList.remove('is-swapping');
      next.src = src;
    }
  }

  tabs.forEach((btn) => {
    btn.addEventListener('click', () => selectTab(btn));
  });

  // ── Changelog Search ──
  const searchInput = document.getElementById('cl-search');
  const statusEl = document.getElementById('cl-status');
  const items = Array.from(document.querySelectorAll('.tl-item'));

  function filterChangelog() {
    const q = (searchInput?.value || '').trim().toLowerCase();
    if (!q) {
      items.forEach((el) => { el.hidden = false; });
      if (statusEl) statusEl.textContent = '';
      return;
    }
    let count = 0;
    items.forEach((el) => {
      const match = (el.dataset.search || '').includes(q);
      el.hidden = !match;
      if (match) count += 1;
    });
    if (statusEl) {
      statusEl.textContent = count > 0 ? `找到 ${count} 个匹配版本` : '未找到匹配的更新记录';
    }
  }

  searchInput?.addEventListener('input', filterChangelog);

  window.addEventListener('keydown', (e) => {
    if (e.key === '/' && document.activeElement !== searchInput && !e.ctrlKey && !e.metaKey) {
      const tag = document.activeElement?.tagName;
      if (tag !== 'INPUT' && tag !== 'TEXTAREA') {
        e.preventDefault();
        searchInput?.focus();
      }
    }
  });
})();

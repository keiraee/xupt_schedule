import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [out, siteArg] = process.argv.slice(2);
if (!out || !siteArg) {
  console.error('usage: render_site.mjs <site dir> <site url>');
  process.exit(64);
}
const siteUrl = new URL(siteArg.replace(/\/*$/, '/')).href;
const repoUrl = 'https://github.com/keiraee/xupt_schedule';
const rawProxy = process.env.SITE_GH_PROXY ?? 'https://gh.keiraee.top/';
const proxyPrefix = rawProxy.trim()
  ? `${rawProxy.trim().replace(/\/+$/, '')}/`
  : '';
const rawStatsSrc =
  process.env.SITE_STATS_SRC ??
  'https://stats.keiraee.top/script.js?siteId=7401e07d-da3a-42f4-a4bb-361e7aa8d8ae';
const statsScriptTag = rawStatsSrc.trim()
  ? `<script defer src="${escapeHtml(rawStatsSrc.trim())}"></script>`
  : '';

function withProxy(url) {
  if (!proxyPrefix) return url;
  if (!url.startsWith('https://github.com/')) return url;
  return `${proxyPrefix}${url}`;
}

function escapeHtml(str) {
  return String(str)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

function formatBytes(bytes) {
  if (!Number.isFinite(bytes) || bytes <= 0) return '';
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

function parseChangelog(md) {
  const versions = [];
  let current = null;
  let section = null;

  for (const rawLine of md.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line) continue;

    const verMatch = line.match(/^##\s+(v?[\d.]+(?:-[\w.]+)?)(?:\s*\(([^)]+)\))?/);
    if (verMatch) {
      current = {
        tag: verMatch[1].startsWith('v') ? verMatch[1] : `v${verMatch[1]}`,
        date: (verMatch[2] || '').trim(),
        features: [],
        fixes: [],
        others: [],
      };
      versions.push(current);
      section = 'others';
      continue;
    }
    if (!current) continue;

    if (line.startsWith('###')) {
      const h = line.replace(/^###\s*/, '');
      if (/新功能|新增|feature/i.test(h)) section = 'features';
      else if (/修复|bug|fix/i.test(h)) section = 'fixes';
      else section = 'others';
      continue;
    }

    const bullet = line.replace(/^[-*•]\s+/, '').trim();
    if (bullet && section) {
      current[section].push(bullet);
    }
  }
  return versions;
}

function abiMeta(name) {
  const lower = name.toLowerCase();
  if (lower.includes('arm64-v8a')) {
    return {
      slug: 'arm64-v8a',
      title: 'ARM64-v8a',
      desc: '主流安卓手机与平板',
      recommended: true,
      order: 0,
    };
  }
  if (lower.includes('armeabi-v7a')) {
    return {
      slug: 'armeabi-v7a',
      title: 'ARMv7a',
      desc: '旧款 32 位设备',
      recommended: false,
      order: 1,
    };
  }
  if (lower.includes('x86_64')) {
    return {
      slug: 'x86_64',
      title: 'x86_64',
      desc: '模拟器与 x86 设备',
      recommended: false,
      order: 2,
    };
  }
  return {
    slug: 'universal',
    title: name,
    desc: '通用安装包',
    recommended: false,
    order: 3,
  };
}

function renderDownloadCards(release, latestTag) {
  const assets = (release?.assets || []).filter((a) =>
    String(a.name || '').toLowerCase().endsWith('.apk'),
  );
  if (!assets.length) {
    return `<li class="dl-empty"><a class="btn btn-primary" href="${repoUrl}/releases/latest" target="_blank" rel="noopener" data-track="outbound_click" data-track-target="releases" data-track-location="download">前往 GitHub Releases 下载 ${escapeHtml(latestTag)}</a></li>`;
  }

  return assets
    .map((a) => ({ ...a, meta: abiMeta(a.name) }))
    .sort((a, b) => a.meta.order - b.meta.order)
    .map(({ name, size, digest, meta }) => {
      const directUrl = `${repoUrl}/releases/download/${encodeURIComponent(latestTag)}/${encodeURIComponent(name)}`;
      const downloadUrl = withProxy(directUrl);
      const sha = String(digest || '').replace(/^sha256:/i, '');
      const badge = meta.recommended ? '<span class="tag-rec">推荐</span>' : '';
      const shaHtml = sha
        ? `<button type="button" class="sha-link" data-copy="${escapeHtml(sha)}" data-abi="${escapeHtml(meta.slug)}" data-version="${escapeHtml(latestTag)}" title="复制 SHA256">SHA256</button>`
        : '';
      const directLink = proxyPrefix
        ? `<a class="sha-link direct-link" href="${directUrl}" rel="noopener" data-track="download_click" data-track-abi="${escapeHtml(meta.slug)}" data-track-source="direct" data-track-location="card" data-track-version="${escapeHtml(latestTag)}">直连</a>`
        : '';
      const dlSource = proxyPrefix ? 'proxy' : 'direct';
      return `<li class="dl-row${meta.recommended ? ' is-rec' : ''}">
  <div class="dl-info">
    <div class="dl-name"><strong>${escapeHtml(meta.title)}</strong>${badge}</div>
    <div class="dl-meta">
      <span class="keep">${escapeHtml(meta.desc)}</span>
      <span class="keep num">${escapeHtml(formatBytes(size))}</span>
      ${directLink}
      ${shaHtml}
    </div>
  </div>
  <a class="btn ${meta.recommended ? 'btn-primary' : 'btn-outline'}" href="${downloadUrl}" rel="noopener" data-track="download_click" data-track-abi="${escapeHtml(meta.slug)}" data-track-source="${dlSource}" data-track-location="card" data-track-version="${escapeHtml(latestTag)}">下载</a>
</li>`;
    })
    .join('\n');
}

function renderTimeline(versions) {
  return versions
    .map((v, idx) => {
      const open = idx === 0;
      const feat = v.features.length
        ? `<div class="log-group">
      <h4>新功能</h4>
      <ul>${v.features.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const fix = v.fixes.length
        ? `<div class="log-group">
      <h4>Bug 修复</h4>
      <ul>${v.fixes.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const other = v.others.length
        ? `<div class="log-group">
      <ul>${v.others.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const dateStr = v.date ? `<time class="num" datetime="${escapeHtml(v.date)}">${escapeHtml(v.date)}</time>` : '';
      return `<article class="log-item${open ? ' is-open' : ''}">
  <button class="log-trigger" type="button" aria-expanded="${open}">
    <span class="log-trigger-left">
      <strong class="log-ver num">${escapeHtml(v.tag)}</strong>
      ${open ? '<span class="tag-rec">最新</span>' : ''}
    </span>
    <span class="log-trigger-right">
      ${dateStr}
      <svg class="log-chevron" viewBox="0 0 20 20" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 8 4 4 4-4"/></svg>
    </span>
  </button>
  <div class="log-collapse">
    <div class="log-collapse-inner">
      <div class="log-body">
        ${feat}${fix}${other}
        <a class="log-ext" href="${repoUrl}/releases/tag/${encodeURIComponent(v.tag)}" target="_blank" rel="noopener" data-track="outbound_click" data-track-target="release_tag" data-track-location="changelog" data-track-version="${escapeHtml(v.tag)}">在 GitHub 查看此版本</a>
      </div>
    </div>
  </div>
</article>`;
    })
    .join('\n');
}

const templatePath = join(out, 'index.html');
const changelogPath = join(out, 'CHANGELOG.md');
const releasePath = join(out, 'release.json');

const template = readFileSync(templatePath, 'utf8');
const versions = existsSync(changelogPath)
  ? parseChangelog(readFileSync(changelogPath, 'utf8'))
  : [];
const release = existsSync(releasePath)
  ? JSON.parse(readFileSync(releasePath, 'utf8'))
  : null;

const latestTag = release?.tag || versions[0]?.tag || 'v1.3.0';
const latestDate = (release?.publishedAt || '').slice(0, 10) || versions[0]?.date || '';
const stars = typeof release?.stars === 'number' ? release.stars : null;
const primaryAsset =
  (release?.assets || []).find((a) => String(a.name).toLowerCase().includes('arm64-v8a')) ||
  (release?.assets || []).find((a) => String(a.name).toLowerCase().endsWith('.apk'));
const primaryAssetMeta = primaryAsset ? abiMeta(primaryAsset.name) : null;
const primarySource = primaryAsset ? (proxyPrefix ? 'proxy' : 'direct') : 'releases';
const primaryDownloadUrl = primaryAsset
  ? withProxy(
      `${repoUrl}/releases/download/${encodeURIComponent(latestTag)}/${encodeURIComponent(primaryAsset.name)}`,
    )
  : `${repoUrl}/releases/latest`;

const ldJson = JSON.stringify({
  '@context': 'https://schema.org',
  '@type': 'SoftwareApplication',
  name: '西邮课表',
  url: siteUrl,
  description: '西安邮电大学研究生课表 Android 客户端：直连教务、离线可读、7 天一屏课表、考场倒计时、成绩看板与霞鹜文楷暖墨纸面设计。',
  inLanguage: 'zh-CN',
  applicationCategory: 'EducationApplication',
  operatingSystem: 'Android',
  image: `${siteUrl}images/schedule.png`,
  downloadUrl: primaryDownloadUrl,
  softwareVersion: latestTag.replace(/^v/, ''),
  ...(latestDate ? { dateModified: latestDate } : {}),
  isAccessibleForFree: true,
  offers: { '@type': 'Offer', price: '0', priceCurrency: 'CNY' },
  sameAs: [repoUrl],
});

const replacements = {
  '__SITE_URL__': siteUrl,
  '__STATS_SCRIPT__': statsScriptTag,
  '__LATEST_TAG__': escapeHtml(latestTag),
  '__LATEST_DATE__': escapeHtml(latestDate),
  '__PRIMARY_DOWNLOAD_URL__': escapeHtml(primaryDownloadUrl),
  '__PRIMARY_ABI__': escapeHtml(primaryAssetMeta ? primaryAssetMeta.slug : 'releases'),
  '__PRIMARY_SOURCE__': escapeHtml(primarySource),
  '__PRIMARY_SIZE__': escapeHtml(primaryAsset ? formatBytes(primaryAsset.size) : ''),
  '__STARS_BADGE__':
    stars !== null && stars > 0 ? `<span class="star-count num">★ ${stars}</span>` : '',
  '__DOWNLOAD_ITEMS__': renderDownloadCards(release, latestTag),
  '__TIMELINE_ITEMS__': renderTimeline(versions),
  '__VERSION_COUNT__': String(versions.length),
  '__LD_JSON__': ldJson,
};

let html = template;
for (const [token, val] of Object.entries(replacements)) {
  html = html.replaceAll(token, val);
}

writeFileSync(templatePath, html, 'utf8');
console.log(`rendered ${templatePath} (${latestTag}, ${versions.length} releases)`);

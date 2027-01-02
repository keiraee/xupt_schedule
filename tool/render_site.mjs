import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [out, siteArg] = process.argv.slice(2);
if (!out || !siteArg) {
  console.error('usage: render_site.mjs <site dir> <site url>');
  process.exit(64);
}
const siteUrl = new URL(siteArg.replace(/\/*$/, '/')).href;
const repoUrl = 'https://github.com/keiraee/xupt_schedule';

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
      abi: 'arm64-v8a',
      title: 'ARM64-v8a（推荐）',
      desc: '绝大多数主流安卓手机与平板',
      recommended: true,
      order: 0,
    };
  }
  if (lower.includes('armeabi-v7a')) {
    return {
      abi: 'armeabi-v7a',
      title: 'ARMv7a（32 位）',
      desc: '较老款 32 位安卓设备',
      recommended: false,
      order: 1,
    };
  }
  if (lower.includes('x86_64')) {
    return {
      abi: 'x86_64',
      title: 'x86_64',
      desc: '安卓模拟器或 x86 平板设备',
      recommended: false,
      order: 2,
    };
  }
  return {
    abi: 'apk',
    title: name,
    desc: '通用 Android 安装包',
    recommended: false,
    order: 3,
  };
}

function renderDownloadCards(release, latestTag) {
  const assets = (release?.assets || []).filter((a) =>
    String(a.name || '').toLowerCase().endsWith('.apk'),
  );
  if (!assets.length) {
    return `<li class="dl-empty"><a class="btn btn-primary" href="${repoUrl}/releases/latest" target="_blank" rel="noopener">前往 GitHub Releases 下载 ${escapeHtml(latestTag)}</a></li>`;
  }

  return assets
    .map((a) => ({ ...a, meta: abiMeta(a.name) }))
    .sort((a, b) => a.meta.order - b.meta.order)
    .map(({ name, size, digest, meta }) => {
      const url = `${repoUrl}/releases/download/${encodeURIComponent(latestTag)}/${encodeURIComponent(name)}`;
      const sha = String(digest || '').replace(/^sha256:/i, '');
      const badge = meta.recommended ? '<span class="pill pill-accent">推荐</span>' : '';
      const shaHtml = sha
        ? `<button type="button" class="sha-btn" data-copy="${escapeHtml(sha)}" title="点击复制 SHA256">SHA256: <code>${escapeHtml(sha.slice(0, 12))}…</code></button>`
        : '';
      return `<li class="dl-item${meta.recommended ? ' is-recommended' : ''}">
  <div class="dl-item-info">
    <div class="dl-item-title">${escapeHtml(meta.title)}${badge}</div>
    <div class="dl-item-desc">${escapeHtml(meta.desc)} · <span class="num">${escapeHtml(formatBytes(size))}</span></div>
    ${shaHtml}
  </div>
  <a class="btn ${meta.recommended ? 'btn-primary' : 'btn-ghost'}" href="${url}" rel="noopener">下载</a>
</li>`;
    })
    .join('\n');
}

function renderTimeline(versions) {
  return versions
    .map((v, idx) => {
      const feat = v.features.length
        ? `<div class="tl-group">
      <h4><span class="dot dot-ink" aria-hidden="true"></span>新功能</h4>
      <ul>${v.features.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const fix = v.fixes.length
        ? `<div class="tl-group">
      <h4><span class="dot dot-muted" aria-hidden="true"></span>Bug 修复</h4>
      <ul>${v.fixes.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const other = v.others.length
        ? `<div class="tl-group">
      <ul>${v.others.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
    </div>`
        : '';
      const isLatest = idx === 0 ? '<span class="pill pill-accent">最新</span>' : '';
      const dateStr = v.date ? `<time class="num" datetime="${escapeHtml(v.date)}">${escapeHtml(v.date)}</time>` : '';
      const searchText = [v.tag, v.date, ...v.features, ...v.fixes, ...v.others]
        .join(' ')
        .toLowerCase();
      return `<article class="tl-item" data-search="${escapeHtml(searchText)}">
  <div class="tl-head">
    <div class="tl-ver-wrap">
      <a class="tl-ver num" href="${repoUrl}/releases/tag/${encodeURIComponent(v.tag)}" target="_blank" rel="noopener">${escapeHtml(v.tag)}</a>
      ${isLatest}
    </div>
    ${dateStr}
  </div>
  <div class="tl-body">${feat}${fix}${other}</div>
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
const primaryDownloadUrl = primaryAsset
  ? `${repoUrl}/releases/download/${encodeURIComponent(latestTag)}/${encodeURIComponent(primaryAsset.name)}`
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
  '__LATEST_TAG__': escapeHtml(latestTag),
  '__LATEST_DATE__': escapeHtml(latestDate),
  '__PRIMARY_DOWNLOAD_URL__': escapeHtml(primaryDownloadUrl),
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

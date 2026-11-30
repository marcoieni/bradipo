const cards = [...document.querySelectorAll('.design-card')];
const filters = [...document.querySelectorAll('[data-filter]')];
const key = 'bradipo-design-shortlist-v1';
let saved;
try {
  const values = JSON.parse(localStorage.getItem(key) || '[]');
  saved = new Set(Array.isArray(values) ? values : []);
} catch {
  saved = new Set();
}
let onlySaved = false;
function updateCards() {
  let visibleCount = 0;
  let savedCount = 0;
  for (const card of cards) {
    const selected = saved.has(card.dataset.design);
    const button = card.querySelector('.save');
    button.setAttribute('aria-pressed', String(selected));
    button.textContent = selected ? '★' : '☆';
    card.hidden = onlySaved && !selected;
    if (!card.hidden) visibleCount++;
    if (selected) savedCount++;
  }
  document.querySelector('[data-count]').textContent = savedCount;
  document.querySelector('#empty').hidden = visibleCount > 0;
}
for (const card of cards) {
  const link = card.querySelector('.card-link');
  link.href = link.dataset.review;
  const button = card.querySelector('.save');
  button.hidden = false;
  button.addEventListener('click', () => {
    const id = card.dataset.design;
    if (saved.has(id)) saved.delete(id);
    else saved.add(id);
    try { localStorage.setItem(key, JSON.stringify([...saved])); }
    catch { /* The shortlist is still usable in memory. */ }
    if (onlySaved) filters[1].focus();
    updateCards();
  });
}
for (const filter of filters) {
  filter.addEventListener('click', () => {
    onlySaved = filter.dataset.filter === 'saved';
    for (const item of filters) item.setAttribute('aria-pressed', String(item === filter));
    updateCards();
  });
}
document.querySelector('.filter-options').hidden = false;
updateCards();

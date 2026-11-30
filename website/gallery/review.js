const selector = document.querySelector('#design');
const frame = document.querySelector('#site');
const standalone = document.querySelector('#standalone');
function showDesign() {
  const slug = location.hash.slice(1);
  selector.value = slug;
  if (selector.selectedIndex < 0) selector.selectedIndex = 0;
  const path = 'designs/' + selector.value + '/index.html';
  frame.src = path;
  frame.title = 'Bradipo website — ' + selector.selectedOptions[0].textContent;
  document.title = selector.selectedOptions[0].textContent + ' · Bradipo design index';
  standalone.href = path;
}
selector.addEventListener('change', () => { location.hash = selector.value; });
for (const control of document.querySelectorAll('[data-step]')) {
  control.addEventListener('click', () => {
    const count = selector.options.length;
    selector.selectedIndex = (selector.selectedIndex + Number(control.dataset.step) + count) % count;
    location.hash = selector.value;
  });
}
window.addEventListener('hashchange', showDesign);
showDesign();

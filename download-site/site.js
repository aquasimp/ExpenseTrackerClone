const buttons = [...document.querySelectorAll('[data-view]')];
const screenImage = document.querySelector('#screen');
const notice = document.querySelector('#notice');
let request = 0;

async function select(button) {
  const current = ++request;
  const next = new Image();
  next.src = '/screens/' + button.dataset.view + '.png';
  try {
    await next.decode();
    if (current !== request) return;
    screenImage.src = next.src;
    screenImage.alt = 'Xencia ' + button.textContent + ' screen with example data';
    for (const option of buttons) option.setAttribute('aria-pressed', String(option === button));
    notice.textContent = '';
    if (!matchMedia('(prefers-reduced-motion: reduce)').matches) {
      screenImage.animate?.([{opacity:.45, transform:'translateY(8px)'}, {opacity:1, transform:'none'}], {duration:270, easing:'ease-out'});
    }
  } catch {
    if (current === request) notice.textContent = 'Preview unavailable. Try again.';
  }
}
buttons.forEach((button, i) => {
  button.onclick = () => select(button);
  button.onkeydown = e => {
    if (!['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(e.key)) return;
    e.preventDefault();
    const index = e.key === 'Home' ? 0 : e.key === 'End' ? buttons.length - 1 :
      (i + (e.key === 'ArrowRight' ? 1 : -1) + buttons.length) % buttons.length;
    buttons[index].focus();
    select(buttons[index]);
  };
});
let startX, startY;
screenImage.addEventListener('touchstart', e => {
  startX = e.touches[0].clientX;
  startY = e.touches[0].clientY;
}, {passive:true});
screenImage.addEventListener('touchend', e => {
  const dx = e.changedTouches[0].clientX - startX;
  if (Math.abs(dx) < 45 || Math.abs(dx) < Math.abs(e.changedTouches[0].clientY - startY)) return;
  const i = buttons.findIndex(b => b.getAttribute('aria-pressed') === 'true');
  select(buttons[(i + (dx < 0 ? 1 : -1) + buttons.length) % buttons.length]);
});
document.querySelector('#copy').onclick = async function () {
  const hash = document.querySelector('#hash');
  try {
    await navigator.clipboard.writeText(hash.textContent);
    this.textContent = 'Copied';
  } catch {
    const range = document.createRange();
    range.selectNodeContents(hash);
    window.getSelection().removeAllRanges();
    window.getSelection().addRange(range);
    this.textContent = 'Selected for manual copy';
  }
};

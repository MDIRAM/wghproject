const toggle = document.querySelector('.menu-toggle');
const menu = document.querySelector('#menu');
const links = [...menu.querySelectorAll('a')];

function setMenu(open) {
  menu.classList.toggle('open', open);
  toggle.setAttribute('aria-expanded', String(open));
}

toggle.addEventListener('click', () => setMenu(!menu.classList.contains('open')));
document.addEventListener('click', event => {
  if (!toggle.contains(event.target)) setMenu(false);
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menu.classList.contains('open')) {
    setMenu(false);
    toggle.focus();
  }
});

const sections = links.map(link => document.querySelector(link.hash));
function updateLocation() {
  const atBottom = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 1;
  const current = atBottom ? sections.length - 1 :
    sections.findLastIndex(section => section.getBoundingClientRect().top <= 120);
  links.forEach((link, index) => {
    if (index === current && !link.hasAttribute('aria-current')) {
      link.setAttribute('aria-current', 'location');
    } else if (index !== current) {
      link.removeAttribute('aria-current');
    }
  });
}

window.addEventListener('scroll', updateLocation, { passive: true });
window.addEventListener('resize', updateLocation);
updateLocation();

const preview = document.querySelector('dialog');
const image = preview.querySelector('img');
for (const button of document.querySelectorAll('.phone, .screens button')) {
  button.addEventListener('click', () => {
    const screenshot = button.querySelector('img');
    image.src = screenshot.src;
    image.alt = screenshot.alt;
    preview.showModal();
  });
}
preview.addEventListener('click', event => {
  if (event.target === preview) preview.close();
});

const menu = document.getElementById('menu-toggle');
menu?.addEventListener('click', () => {
    const open = document.body.classList.toggle('menu-open');
    menu.setAttribute('aria-expanded', String(open));
});
document.querySelectorAll('.nav-item').forEach(link => link.addEventListener('click', () => {
    document.body.classList.remove('menu-open');
    menu?.setAttribute('aria-expanded', 'false');
}));
document.querySelectorAll('[data-dialog]').forEach(button => button.addEventListener('click', () => {
    document.getElementById(button.dataset.dialog)?.showModal();
}));
document.querySelectorAll('[data-close]').forEach(button => button.addEventListener('click', () => button.closest('dialog').close()));
document.querySelector('dialog[data-reopen]')?.showModal();
document.addEventListener('keydown', event => {
    if (event.key === 'Escape') {
        document.body.classList.remove('menu-open');
        menu?.setAttribute('aria-expanded', 'false');
    }
});

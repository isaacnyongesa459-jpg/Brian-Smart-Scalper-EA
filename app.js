(() => {
  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => {
      navigator.serviceWorker.register('./service-worker.js', { scope: './' }).catch((error) => {
        console.error('App offline support could not be registered:', error);
      });
    });
  }

  let installPrompt = null;
  const installButton = document.querySelector('[data-install-app]');
  const installMessage = document.querySelector('[data-install-message]');

  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault();
    installPrompt = event;
    if (installButton) {
      installButton.hidden = false;
      installButton.textContent = 'Install app';
    }
    if (installMessage) installMessage.textContent = 'Your browser supports direct installation. Select “Install app” to continue.';
  });

  if (installButton) {
    installButton.addEventListener('click', async () => {
      if (!installPrompt) {
        if (installMessage) installMessage.textContent = 'Use your browser menu: choose “Install app” or “Add to Home Screen”. On iPhone or iPad, open Share in Safari, then choose “Add to Home Screen”.';
        return;
      }
      installPrompt.prompt();
      const choice = await installPrompt.userChoice;
      if (installMessage) installMessage.textContent = choice.outcome === 'accepted'
        ? 'Installation started. Follow your browser’s prompts to finish.'
        : 'Installation was dismissed. You can install later from your browser menu.';
      installPrompt = null;
      installButton.hidden = true;
    });
  }

  window.addEventListener('appinstalled', () => {
    if (installMessage) installMessage.textContent = 'Brian Smart Scalper EA has been installed on this device.';
    if (installButton) installButton.hidden = true;
  });
})();

import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import './index.css';
import App from './App';
import { applyDocumentMeta, detectInitialLocale, loadMessages } from './i18n';

async function bootstrap() {
  const initialLocale = detectInitialLocale();
  const initialMessages = await loadMessages(initialLocale);
  applyDocumentMeta(initialLocale, initialMessages);

  if (typeof document !== 'undefined' && 'fonts' in document) {
    void document.fonts.load('400 16px "Finlandica Headline"');
    if (initialLocale === 'vi') {
      void document.fonts.load('400 16px "Be Vietnam Pro"');
    }
  }

  createRoot(document.getElementById('root')!).render(
    <StrictMode>
      <App initialLocale={initialLocale} initialMessages={initialMessages} />
    </StrictMode>
  );
}

void bootstrap();

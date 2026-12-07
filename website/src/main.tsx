import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import './index.css';
import App from './App';

if (typeof document !== 'undefined' && 'fonts' in document) {
  void document.fonts.load('400 16px "Finlandica Headline"');
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>
);

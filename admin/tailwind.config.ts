import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        ink: '#0A0C10',
        surface: '#141821',
        surfaceAlt: '#1C2230',
        brand: '#4F8CFF',
        accent: '#22D3A6',
        danger: '#EF4444',
        warning: '#F5A524',
      },
    },
  },
  plugins: [],
};

export default config;

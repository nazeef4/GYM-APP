import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'FlexAnatomy Admin',
  description: 'Administration console for FlexAnatomy content and users',
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}

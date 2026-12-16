import {loadFont as loadOutfit} from '@remotion/google-fonts/Outfit';
import {loadFont as loadInter} from '@remotion/google-fonts/Inter';
import {loadFont as loadAmiri} from '@remotion/google-fonts/Amiri';

const outfit = loadOutfit('normal', {
  weights: ['600', '700', '800', '900'],
  subsets: ['latin'],
});

const inter = loadInter('normal', {
  weights: ['400', '500', '600', '700'],
  subsets: ['latin'],
});

const amiri = loadAmiri('normal', {
  weights: ['700'],
  subsets: ['arabic', 'latin'],
});

export const FONTS = {
  display: outfit.fontFamily,
  sans: inter.fontFamily,
  arabic: amiri.fontFamily,
};

/**
 * Exact UI palette sourced from `lib/core/app_theme.dart` and
 * `lib/screens/public/` & `lib/screens/teacher/teacher_theme.dart`.
 */
export const COLORS = {
  forestGreen: '#1D4314',
  forestDeep: '#122C0C',
  forestFooter: '#0D1E0A',
  emeraldHeroTop: '#17381D',
  emeraldHeroBottom: '#112F1C',
  olivePrimary: '#556C0A',
  oliveDark: '#3F5104',
  mintAccent: '#E8F5E9',
  mintLight: '#D4EAD4',
  mintGlow: '#A7F3D0',
  goldAccent: '#D4AF37',
  goldSoft: '#F9E8A2',
  softBg: '#F8FAF7',
  bgLight: '#F8FAFC',
  borderLight: '#E2E8F0',
  textPrimary: '#0F172A',
  textSecondary: '#475569',
  textMuted: '#94A3B8',
  success: '#10B981',
  skyAccent: '#0284C7',
  white: '#FFFFFF',
} as const;

export const VIDEO_FPS = 30;
export const VIDEO_WIDTH = 1080;
export const VIDEO_HEIGHT = 1920;
export const TOTAL_DURATION_FRAMES = 720; // 24.0 seconds @ 30fps

// Exact scene timing synchronized with demo.mp4 (529 frames @ 30fps)
export const TIMING = {
  introEnd: 114,
  showcaseStart: 102,
  showcaseDuration: 529, // frames 102..631
  outroStart: 618,
  outroDuration: 102, // frames 618..720
} as const;

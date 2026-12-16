import React from 'react';
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from 'remotion';
import {ArrowRight, CheckCircle2, MapPin} from 'lucide-react';
import {COLORS, FONTS} from '../theme';

const HIGHLIGHTS = [
  'Public Showcase',
  'Admin Console',
  'Teacher Portal',
  'Student & Parent PDF',
];

export const OutroScene: React.FC = () => {
  const frame = useCurrentFrame(); // 0..101 (3.4s)
  const {fps} = useVideoConfig();

  const enterOpacity = interpolate(frame, [0, 15], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

  // Clean fade-out at the very end (last ~0.65s = frames 82..102)
  const fadeOutOpacity = interpolate(frame, [82, 102], [1, 0], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

  const logoSpring = spring({
    frame,
    fps,
    config: {damping: 14, stiffness: 130},
  });

  const titleSpring = spring({
    frame: frame - 10,
    fps,
    config: {damping: 15, stiffness: 135},
  });

  const ctaSpring = spring({
    frame: frame - 22,
    fps,
    config: {damping: 14, stiffness: 145},
  });

  const footerSpring = spring({
    frame: frame - 32,
    fps,
    config: {damping: 16, stiffness: 130},
  });

  return (
    <AbsoluteFill
      style={{
        opacity: enterOpacity,
        backgroundColor: '#000000',
      }}
    >
      <AbsoluteFill
        style={{
          opacity: fadeOutOpacity,
          background: `radial-gradient(circle at 50% 35%, ${COLORS.white} 0%, ${COLORS.softBg} 52%, ${COLORS.mintAccent} 100%)`,
          justifyContent: 'center',
          alignItems: 'center',
          padding: '0 64px',
        }}
      >
        {/* Subtle Decorative Top & Bottom Borders */}
        <div
          style={{
            position: 'absolute',
            top: 0,
            left: 0,
            right: 0,
            height: 12,
            background: `linear-gradient(90deg, ${COLORS.forestGreen}, ${COLORS.goldAccent}, ${COLORS.forestGreen})`,
          }}
        />

        <div
          style={{
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            textAlign: 'center',
            maxWidth: 920,
          }}
        >
          {/* Official Institution Logo Lockup from Project Assets */}
          <div
            style={{
              opacity: logoSpring,
              transform: `scale(${0.86 + logoSpring * 0.14})`,
              backgroundColor: COLORS.white,
              borderRadius: 36,
              padding: '34px 48px',
              border: `2px solid ${COLORS.borderLight}`,
              boxShadow: '0 26px 65px rgba(29, 67, 20, 0.14)',
              marginBottom: 42,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              gap: 20,
            }}
          >
            <Img
              src={staticFile('logo.png')}
              style={{
                width: 520,
                height: 'auto',
                objectFit: 'contain',
                display: 'block',
              }}
            />
            <div
              style={{
                padding: '8px 22px',
                borderRadius: 999,
                backgroundColor: COLORS.mintAccent,
                border: `1px solid ${COLORS.forestGreen}28`,
                fontFamily: FONTS.sans,
                fontSize: 20,
                fontWeight: 700,
                letterSpacing: 1.8,
                color: COLORS.forestGreen,
              }}
            >
              AL FATAH INTEGRATED DARS
            </div>
          </div>

          {/* Strong Academic Headline */}
          <div
            style={{
              opacity: titleSpring,
              transform: `translateY(${(1 - titleSpring) * 24}px)`,
              fontFamily: FONTS.display,
              fontSize: 64,
              fontWeight: 900,
              color: COLORS.textPrimary,
              lineHeight: 1.08,
              letterSpacing: -0.8,
            }}
          >
            Smart Academic Excellence,
            <br />
            <span style={{color: COLORS.forestGreen}}>Rooted in Tradition</span>
          </div>

          {/* 4 Unified Role Badges */}
          <div
            style={{
              opacity: titleSpring,
              transform: `translateY(${(1 - titleSpring) * 18}px)`,
              display: 'flex',
              flexWrap: 'wrap',
              justifyContent: 'center',
              gap: 12,
              marginTop: 28,
              marginBottom: 42,
            }}
          >
            {HIGHLIGHTS.map((item) => (
              <div
                key={item}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 8,
                  padding: '10px 20px',
                  borderRadius: 999,
                  backgroundColor: COLORS.white,
                  border: `1.5px solid ${COLORS.forestGreen}28`,
                  fontFamily: FONTS.sans,
                  fontSize: 21,
                  fontWeight: 700,
                  color: COLORS.forestGreen,
                }}
              >
                <CheckCircle2 size={18} color={COLORS.success} />
                <span>{item}</span>
              </div>
            ))}
          </div>

          {/* Call-To-Action Banner Card */}
          <div
            style={{
              opacity: ctaSpring,
              transform: `translateY(${(1 - ctaSpring) * 26}px) scale(${0.94 + ctaSpring * 0.06})`,
              width: '100%',
              padding: '32px 38px',
              borderRadius: 28,
              background: `linear-gradient(135deg, ${COLORS.forestGreen} 0%, ${COLORS.emeraldHeroBottom} 100%)`,
              boxShadow: '0 24px 55px rgba(29, 67, 20, 0.28)',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              gap: 16,
            }}
          >
            <div
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 14,
                padding: '14px 32px',
                borderRadius: 18,
                backgroundColor: COLORS.goldAccent,
                color: COLORS.forestGreen,
                fontFamily: FONTS.display,
                fontSize: 34,
                fontWeight: 800,
              }}
            >
              <span>Download App & Open Portal</span>
              <ArrowRight size={30} strokeWidth={2.8} />
            </div>

            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 24,
                fontWeight: 600,
                color: COLORS.mintAccent,
              }}
            >
              Android APK • Web App • Student & Parent Portal
            </div>
          </div>

          {/* Campus Footer & Social Handles */}
          <div
            style={{
              opacity: footerSpring,
              transform: `translateY(${(1 - footerSpring) * 16}px)`,
              marginTop: 34,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              gap: 8,
            }}
          >
            <div
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 8,
                fontFamily: FONTS.sans,
                fontSize: 23,
                fontWeight: 700,
                color: COLORS.forestGreen,
              }}
            >
              <MapPin size={22} color={COLORS.forestGreen} />
              <span>Masjidul Fatah, Pulamanthole • Malappuram, Kerala</span>
            </div>
            <div
              style={{
                fontFamily: FONTS.sans,
                fontSize: 20,
                fontWeight: 600,
                color: COLORS.textSecondary,
              }}
            >
              Instagram: @masjidalfatah_puml • Facebook: Masjidul Fatah
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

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
import {COLORS, FONTS} from '../theme';

const ROLE_PILLS = [
  'Public & Admissions',
  'Admin Console',
  'Mudarris Portal',
  'Student & Parent',
];

export const DynamicIntro: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();

  const exitOpacity = interpolate(frame, [96, 114], [1, 0], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  const exitScale = interpolate(frame, [96, 114], [1, 1.08], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

  const emblemScale = spring({
    frame,
    fps,
    config: {damping: 14, stiffness: 140, mass: 0.9},
  });

  const arabicReveal = spring({
    frame: frame - 12,
    fps,
    config: {damping: 16, stiffness: 130},
  });

  const titleReveal = spring({
    frame: frame - 20,
    fps,
    config: {damping: 15, stiffness: 130},
  });

  const locationReveal = spring({
    frame: frame - 32,
    fps,
    config: {damping: 16, stiffness: 140},
  });

  const taglineReveal = spring({
    frame: frame - 44,
    fps,
    config: {damping: 16, stiffness: 120},
  });

  const shimmerX = interpolate(frame, [20, 95], [-380, 580], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });

  const ringRotate = interpolate(frame, [0, 114], [0, 35]);

  return (
    <AbsoluteFill
      style={{
        opacity: exitOpacity,
        transform: `scale(${exitScale})`,
        background: `radial-gradient(circle at 50% 28%, #25571A 0%, ${COLORS.emeraldHeroTop} 40%, ${COLORS.forestFooter} 100%)`,
        overflow: 'hidden',
        justifyContent: 'center',
        alignItems: 'center',
      }}
    >
      {/* Ambient emerald & gold glows */}
      <div
        style={{
          position: 'absolute',
          top: 220,
          width: 780,
          height: 780,
          borderRadius: '50%',
          background:
            'radial-gradient(circle, rgba(212,175,55,0.16) 0%, rgba(16,185,129,0.08) 45%, transparent 72%)',
          filter: 'blur(24px)',
        }}
      />

      {/* Subtle architectural orbital ring */}
      <div
        style={{
          position: 'absolute',
          width: 820,
          height: 820,
          borderRadius: '50%',
          border: '1.5px dashed rgba(212, 175, 55, 0.22)',
          transform: `rotate(${ringRotate}deg) scale(${0.85 + emblemScale * 0.15})`,
          opacity: emblemScale * 0.7,
        }}
      />
      <div
        style={{
          position: 'absolute',
          width: 640,
          height: 640,
          borderRadius: '50%',
          border: '1px solid rgba(200, 230, 201, 0.16)',
          transform: `rotate(${-ringRotate * 0.7}deg) scale(${0.88 + emblemScale * 0.12})`,
          opacity: emblemScale * 0.65,
        }}
      />

      {/* Main Centered Brand Stack */}
      <div
        style={{
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          padding: '0 72px',
          textAlign: 'center',
          zIndex: 2,
        }}
      >
        {/* Top Admission / Launch Pill */}
        <div
          style={{
            opacity: emblemScale,
            transform: `translateY(${(1 - emblemScale) * -20}px)`,
            display: 'flex',
            alignItems: 'center',
            gap: 12,
            padding: '12px 26px',
            borderRadius: 999,
            backgroundColor: 'rgba(212, 175, 55, 0.16)',
            border: '1.5px solid rgba(212, 175, 55, 0.45)',
            marginBottom: 42,
          }}
        >
          <div
            style={{
              width: 10,
              height: 10,
              borderRadius: '50%',
              backgroundColor: COLORS.goldAccent,
              boxShadow: `0 0 14px ${COLORS.goldAccent}`,
            }}
          />
          <span
            style={{
              fontFamily: FONTS.sans,
              fontSize: 22,
              fontWeight: 700,
              letterSpacing: 3,
              color: COLORS.goldSoft,
            }}
          >
            INTRODUCING THE OFFICIAL APP
          </span>
        </div>

        {/* Official App Logo Card matching SplashScreen */}
        <div
          style={{
            transform: `scale(${emblemScale})`,
            opacity: emblemScale,
            width: 210,
            height: 210,
            borderRadius: 52,
            backgroundColor: COLORS.white,
            border: '3px solid rgba(232, 245, 233, 0.9)',
            boxShadow:
              '0 28px 70px rgba(0, 0, 0, 0.45), 0 0 0 12px rgba(255, 255, 255, 0.08)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: 34,
            marginBottom: 46,
            position: 'relative',
            overflow: 'hidden',
          }}
        >
          <Img
            src={staticFile('logo_icon.png')}
            style={{
              width: '100%',
              height: '100%',
              objectFit: 'contain',
            }}
          />
          <div
            style={{
              position: 'absolute',
              top: 0,
              left: 0,
              width: 110,
              height: '140%',
              background:
                'linear-gradient(105deg, transparent 20%, rgba(255,255,255,0.55) 50%, transparent 80%)',
              transform: `translateX(${shimmerX}px) rotate(15deg)`,
            }}
          />
        </div>

        {/* Arabic Calligraphy */}
        <div
          style={{
            opacity: arabicReveal,
            transform: `translateY(${(1 - arabicReveal) * 28}px)`,
            fontFamily: FONTS.arabic,
            fontSize: 64,
            fontWeight: 700,
            color: COLORS.mintLight,
            lineHeight: 1.2,
            marginBottom: 14,
            textShadow: '0 8px 24px rgba(0,0,0,0.35)',
          }}
        >
          مسجد الفتح
        </div>

        {/* App & Institution Name */}
        <div
          style={{
            opacity: titleReveal,
            transform: `translateY(${(1 - titleReveal) * 32}px)`,
            fontFamily: FONTS.display,
            fontSize: 78,
            fontWeight: 900,
            color: COLORS.white,
            lineHeight: 1.06,
            letterSpacing: -1,
            textShadow: '0 12px 32px rgba(0,0,0,0.45)',
          }}
        >
          AL FATAH
          <br />
          INTEGRATED DARS
        </div>

        {/* Location Subtitle */}
        <div
          style={{
            opacity: locationReveal,
            transform: `translateY(${(1 - locationReveal) * 24}px)`,
            marginTop: 24,
            padding: '10px 26px',
            borderRadius: 999,
            backgroundColor: 'rgba(255, 255, 255, 0.1)',
            border: '1px solid rgba(255, 255, 255, 0.22)',
            fontFamily: FONTS.sans,
            fontSize: 28,
            fontWeight: 600,
            color: COLORS.mintAccent,
          }}
        >
          Masjidul Fatah • Pulamanthole, Malappuram
        </div>

        {/* Tagline Card */}
        <div
          style={{
            opacity: taglineReveal,
            transform: `translateY(${(1 - taglineReveal) * 26}px) scale(${0.95 + taglineReveal * 0.05})`,
            marginTop: 48,
            padding: '28px 36px',
            borderRadius: 28,
            backgroundColor: 'rgba(255, 255, 255, 0.08)',
            border: '1.5px solid rgba(212, 175, 55, 0.35)',
            backdropFilter: 'blur(10px)',
            maxWidth: 880,
          }}
        >
          <div
            style={{
              fontFamily: FONTS.display,
              fontSize: 38,
              fontWeight: 700,
              color: COLORS.goldSoft,
              marginBottom: 12,
            }}
          >
            Harmonizing Deen & Modern Excellence
          </div>
          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 25,
              fontWeight: 400,
              color: 'rgba(255,255,255,0.88)',
              lineHeight: 1.45,
            }}
          >
            One unified academic platform connecting Campus, Mudarris, Students & Parents.
          </div>
        </div>

        {/* Staggered Role Chips */}
        <div
          style={{
            display: 'flex',
            flexWrap: 'wrap',
            justifyContent: 'center',
            gap: 14,
            marginTop: 42,
            maxWidth: 880,
          }}
        >
          {ROLE_PILLS.map((role, idx) => {
            const pillSpr = spring({
              frame: frame - (58 + idx * 5),
              fps,
              config: {damping: 14, stiffness: 150},
            });
            return (
              <div
                key={role}
                style={{
                  opacity: pillSpr,
                  transform: `translateY(${(1 - pillSpr) * 18}px) scale(${0.9 + pillSpr * 0.1})`,
                  padding: '10px 22px',
                  borderRadius: 999,
                  backgroundColor: 'rgba(16, 185, 129, 0.16)',
                  border: '1px solid rgba(167, 243, 208, 0.38)',
                  fontFamily: FONTS.sans,
                  fontSize: 22,
                  fontWeight: 600,
                  color: COLORS.mintGlow,
                }}
              >
                {role}
              </div>
            );
          })}
        </div>
      </div>
    </AbsoluteFill>
  );
};

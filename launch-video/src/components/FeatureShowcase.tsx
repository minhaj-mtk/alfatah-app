import React from 'react';
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from 'remotion';
import {
  Award,
  CheckCircle2,
  ClipboardCheck,
  FileText,
  Globe,
  GraduationCap,
  ShieldCheck,
  Users,
} from 'lucide-react';
import {COLORS, FONTS} from '../theme';
import {PhoneMockup} from './PhoneMockup';

interface ShowcaseChapter {
  id: string;
  start: number;
  end: number;
  roleLabel: string;
  headline: string;
  subHeadline?: string;
  subStart?: number;
  chips: string[];
  accentBg: string;
  accentColor: string;
  stepTitle: string;
  icon: 'public' | 'admin' | 'teacher' | 'student';
}

const CHAPTERS: ShowcaseChapter[] = [
  {
    id: 'public',
    start: 0,
    end: 110,
    roleLabel: 'PUBLIC & PARENTS',
    headline: 'Live Campus Showcase',
    chips: ['Our Services', 'Mudarris Directory', 'Student Honors'],
    accentBg: 'rgba(212, 175, 55, 0.18)',
    accentColor: COLORS.goldSoft,
    stepTitle: 'Showcase',
    icon: 'public',
  },
  {
    id: 'admin',
    start: 110,
    end: 246,
    roleLabel: 'ADMIN CONSOLE',
    headline: 'Live Academic Control',
    subHeadline: '4-Step Daily Report Wizard',
    subStart: 166,
    chips: ["Jama'th • Haddad • Qira'th", 'Classes & Batches', 'Projects'],
    accentBg: 'rgba(16, 185, 129, 0.18)',
    accentColor: COLORS.mintGlow,
    stepTitle: 'Admin',
    icon: 'admin',
  },
  {
    id: 'teacher',
    start: 246,
    end: 381,
    roleLabel: 'TEACHER / MUDARRIS',
    headline: 'Mudarris Workspace',
    subHeadline: 'One-Tap Roll Attendance',
    subStart: 307,
    chips: ['Daily Schedule', 'P / A Toggles', 'Marks & PDF'],
    accentBg: 'rgba(212, 175, 55, 0.18)',
    accentColor: COLORS.goldSoft,
    stepTitle: 'Mudarris',
    icon: 'teacher',
  },
  {
    id: 'student',
    start: 381,
    end: 529,
    roleLabel: 'STUDENT & PARENT PORTAL',
    headline: 'Live Progress & Official ID',
    subHeadline: '7-Section A4 PDF Report',
    subStart: 494,
    chips: ['Sulook & Attendance', 'Verified Student ID', 'Share via WhatsApp'],
    accentBg: 'rgba(16, 185, 129, 0.22)',
    accentColor: COLORS.mintGlow,
    stepTitle: 'Student',
    icon: 'student',
  },
];

const renderRoleIcon = (
  icon: ShowcaseChapter['icon'],
  color: string,
): React.ReactNode => {
  const props = {size: 24, color, strokeWidth: 2.3};
  switch (icon) {
    case 'public':
      return <Globe {...props} />;
    case 'admin':
      return <ShieldCheck {...props} />;
    case 'teacher':
      return <ClipboardCheck {...props} />;
    case 'student':
      return <GraduationCap {...props} />;
  }
};

export const FeatureShowcase: React.FC = () => {
  const frame = useCurrentFrame(); // 0..528 relative to showcaseStart
  const {fps} = useVideoConfig();

  const activeIndex = CHAPTERS.findIndex(
    (c) => frame >= c.start && frame < c.end,
  );
  const currentIdx = activeIndex === -1 ? CHAPTERS.length - 1 : activeIndex;
  const chapter = CHAPTERS[currentIdx];
  const localFrame = Math.max(0, frame - chapter.start);

  // Entry & exit transitions for the showcase stage
  const stageEnter = spring({
    frame,
    fps,
    config: {damping: 15, stiffness: 120},
  });
  const stageExit = interpolate(frame, [510, 529], [1, 0], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  const stageOpacity = Math.min(stageEnter, stageExit);

  // Dynamic 3D tilt choreography across the 4 workflows
  const tiltY = interpolate(
    frame,
    [0, 110, 180, 246, 315, 381, 455, 529],
    [-11, -5, 9, 6, -8, -4, 4, 0],
    {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'},
  );
  const tiltX = interpolate(
    frame,
    [0, 110, 246, 381, 475, 529],
    [5, 2, 3.5, 2, 1.5, 0],
    {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'},
  );

  // Smooth subtle zoom-ins on high-detail screens (Daily Report, Attendance, PDF Sheet)
  const phoneZoom = interpolate(
    frame,
    [0, 35, 110, 166, 238, 246, 307, 372, 381, 475, 520, 529],
    [0.86, 0.96, 0.98, 1.03, 1.06, 0.99, 1.05, 1.07, 1.0, 1.07, 1.09, 0.9],
    {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'},
  );

  const phoneTranslateY = interpolate(stageEnter, [0, 1], [140, 28]);

  const sheenOffset = interpolate(
    localFrame,
    [0, 50],
    [-20, 125],
    {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'},
  );

  // Callout entrance spring per chapter
  const calloutSpring = spring({
    frame: localFrame,
    fps,
    config: {damping: 14, stiffness: 160},
  });

  const isSubActive =
    chapter.subHeadline !== undefined &&
    chapter.subStart !== undefined &&
    frame >= chapter.subStart;

  const subSpring =
    isSubActive && chapter.subStart !== undefined
      ? spring({
          frame: frame - chapter.subStart,
          fps,
          config: {damping: 14, stiffness: 170},
        })
      : 1;

  const displayedHeadline =
    isSubActive && chapter.subHeadline ? chapter.subHeadline : chapter.headline;

  // Ambient floating side badge icon per role
  const floatingProgress = Math.sin(frame / 14) * 8;

  return (
    <AbsoluteFill
      style={{
        opacity: stageOpacity,
        background: `radial-gradient(circle at 50% 18%, #214E17 0%, ${COLORS.emeraldHeroTop} 42%, ${COLORS.forestFooter} 100%)`,
        overflow: 'hidden',
      }}
    >
      {/* Ambient Radial Aura */}
      <div
        style={{
          position: 'absolute',
          top: 420,
          left: '50%',
          transform: 'translateX(-50%)',
          width: 860,
          height: 860,
          borderRadius: '50%',
          background:
            currentIdx % 2 === 0
              ? 'radial-gradient(circle, rgba(212,175,55,0.16) 0%, transparent 70%)'
              : 'radial-gradient(circle, rgba(16,185,129,0.18) 0%, transparent 70%)',
          filter: 'blur(36px)',
        }}
      />

      {/* Top Callout Header Zone */}
      <div
        style={{
          position: 'absolute',
          top: 76,
          left: 64,
          right: 64,
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          textAlign: 'center',
          zIndex: 10,
        }}
      >
        {/* Role Pill */}
        <div
          style={{
            opacity: calloutSpring,
            transform: `translateY(${(1 - calloutSpring) * 18}px)`,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 12,
            padding: '10px 24px',
            borderRadius: 999,
            backgroundColor: chapter.accentBg,
            border: `1.5px solid ${chapter.accentColor}66`,
            marginBottom: 18,
          }}
        >
          {renderRoleIcon(chapter.icon, chapter.accentColor)}
          <span
            style={{
              fontFamily: FONTS.sans,
              fontSize: 22,
              fontWeight: 700,
              letterSpacing: 2.2,
              color: chapter.accentColor,
            }}
          >
            {chapter.roleLabel}
          </span>
        </div>

        {/* Dynamic Module Title */}
        <div
          style={{
            opacity: isSubActive ? subSpring : calloutSpring,
            transform: `translateY(${(1 - (isSubActive ? subSpring : calloutSpring)) * 20}px)`,
            fontFamily: FONTS.display,
            fontSize: 54,
            fontWeight: 800,
            color: COLORS.white,
            lineHeight: 1.08,
            letterSpacing: -0.6,
            textShadow: '0 8px 26px rgba(0,0,0,0.4)',
          }}
        >
          {displayedHeadline}
        </div>

        {/* Clean Feature Chips */}
        <div
          style={{
            opacity: calloutSpring,
            transform: `translateY(${(1 - calloutSpring) * 14}px)`,
            display: 'flex',
            flexWrap: 'wrap',
            justifyContent: 'center',
            gap: 10,
            marginTop: 18,
          }}
        >
          {chapter.chips.map((chip) => (
            <div
              key={chip}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 7,
                padding: '7px 16px',
                borderRadius: 999,
                backgroundColor: 'rgba(255,255,255,0.1)',
                border: '1px solid rgba(255,255,255,0.18)',
                fontFamily: FONTS.sans,
                fontSize: 20,
                fontWeight: 600,
                color: COLORS.mintAccent,
              }}
            >
              <CheckCircle2 size={16} color={COLORS.mintGlow} />
              <span>{chip}</span>
            </div>
          ))}
        </div>
      </div>

      {/* Center Smartphone Stage */}
      <div
        style={{
          position: 'absolute',
          top: 335,
          left: 0,
          right: 0,
          display: 'flex',
          justifyContent: 'center',
          alignItems: 'center',
          zIndex: 5,
        }}
      >
        <PhoneMockup
          tiltYDeg={tiltY}
          tiltXDeg={tiltX}
          scale={phoneZoom}
          translateY={phoneTranslateY}
          sheenOffsetPx={sheenOffset}
        />
      </div>

      {/* Floating Contextual Glass Callout Card (Bottom-Left / Bottom-Right Alternating) */}
      <div
        style={{
          position: 'absolute',
          bottom: 165,
          left: currentIdx % 2 === 0 ? 54 : undefined,
          right: currentIdx % 2 === 1 ? 54 : undefined,
          zIndex: 12,
          opacity: calloutSpring,
          transform: `translateY(${(1 - calloutSpring) * 24 + floatingProgress}px)`,
          padding: '16px 22px',
          borderRadius: 22,
          backgroundColor: 'rgba(13, 30, 10, 0.88)',
          border: '1.5px solid rgba(212, 175, 55, 0.45)',
          boxShadow: '0 20px 50px rgba(0,0,0,0.45)',
          display: 'flex',
          alignItems: 'center',
          gap: 14,
          maxWidth: 420,
        }}
      >
        <div
          style={{
            width: 48,
            height: 48,
            borderRadius: 14,
            backgroundColor: 'rgba(212, 175, 55, 0.16)',
            border: '1px solid rgba(212, 175, 55, 0.4)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            flexShrink: 0,
          }}
        >
          {currentIdx === 0 && <Award size={24} color={COLORS.goldSoft} />}
          {currentIdx === 1 && <Users size={24} color={COLORS.mintGlow} />}
          {currentIdx === 2 && (
            <ClipboardCheck size={24} color={COLORS.goldSoft} />
          )}
          {currentIdx === 3 && <FileText size={24} color={COLORS.mintGlow} />}
        </div>
        <div>
          <div
            style={{
              fontFamily: FONTS.sans,
              fontSize: 16,
              fontWeight: 700,
              color: COLORS.goldSoft,
              letterSpacing: 1,
            }}
          >
            {currentIdx === 0 && 'VERIFIED CAMPUS'}
            {currentIdx === 1 && 'REAL-TIME FIRESTORE'}
            {currentIdx === 2 && 'INSTANT SYNC'}
            {currentIdx === 3 && 'OFFICIAL A4 EXPORT'}
          </div>
          <div
            style={{
              fontFamily: FONTS.display,
              fontSize: 22,
              fontWeight: 700,
              color: COLORS.white,
              lineHeight: 1.2,
            }}
          >
            {currentIdx === 0 && 'Events, Honors & Admissions'}
            {currentIdx === 1 && 'Daily Routine & Sulook Audit'}
            {currentIdx === 2 && 'Attendance & Exam Marks'}
            {currentIdx === 3 && 'One-Tap Progress PDF'}
          </div>
        </div>
      </div>

      {/* Bottom 4-Role Progress Stepper Bar */}
      <div
        style={{
          position: 'absolute',
          bottom: 62,
          left: 64,
          right: 64,
          zIndex: 12,
          display: 'grid',
          gridTemplateColumns: 'repeat(4, 1fr)',
          gap: 12,
        }}
      >
        {CHAPTERS.map((ch, idx) => {
          const isCompleted = frame >= ch.end;
          const isActive = idx === currentIdx;
          const fillPct = isCompleted
            ? 100
            : isActive
              ? interpolate(frame, [ch.start, ch.end], [0, 100], {
                  extrapolateLeft: 'clamp',
                  extrapolateRight: 'clamp',
                })
              : 0;

          return (
            <div key={ch.id} style={{display: 'flex', flexDirection: 'column', gap: 8}}>
              <div
                style={{
                  height: 6,
                  borderRadius: 999,
                  backgroundColor: 'rgba(255,255,255,0.16)',
                  overflow: 'hidden',
                }}
              >
                <div
                  style={{
                    width: `${fillPct}%`,
                    height: '100%',
                    borderRadius: 999,
                    background: isActive
                      ? `linear-gradient(90deg, ${COLORS.goldAccent}, ${COLORS.mintGlow})`
                      : COLORS.success,
                  }}
                />
              </div>
              <span
                style={{
                  fontFamily: FONTS.sans,
                  fontSize: 19,
                  fontWeight: isActive ? 700 : 500,
                  color: isActive
                    ? COLORS.white
                    : isCompleted
                      ? COLORS.mintGlow
                      : 'rgba(255,255,255,0.52)',
                  textAlign: 'center',
                }}
              >
                {ch.stepTitle}
              </span>
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

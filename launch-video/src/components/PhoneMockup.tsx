import React from 'react';
import {OffthreadVideo, staticFile} from 'remotion';

interface PhoneMockupProps {
  tiltYDeg: number;
  tiltXDeg: number;
  scale: number;
  translateY: number;
  sheenOffsetPx: number;
}

/**
 * Sleek modern flagship smartphone bezel housing the real 576x1296 screen recording
 * with realistic 3D perspective, soft glass sheen, and grounded ambient shadow.
 */
export const PhoneMockup: React.FC<PhoneMockupProps> = ({
  tiltYDeg,
  tiltXDeg,
  scale,
  translateY,
  sheenOffsetPx,
}) => {
  // Exact 576x1296 (1:2.25) screen dimensions scaled cleanly for 1080x1920
  const screenWidth = 532;
  const screenHeight = 1197;
  const bezelPadding = 15;
  const outerWidth = screenWidth + bezelPadding * 2;
  const outerHeight = screenHeight + bezelPadding * 2;

  return (
    <div
      style={{
        position: 'relative',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        transform: `translateY(${translateY}px) perspective(1800px) rotateY(${tiltYDeg}deg) rotateX(${tiltXDeg}deg) scale(${scale})`,
        transformStyle: 'preserve-3d',
      }}
    >
      {/* Grounded Ambient Shadow */}
      <div
        style={{
          position: 'absolute',
          bottom: -54,
          width: outerWidth * 0.84,
          height: 74,
          borderRadius: '50%',
          background:
            'radial-gradient(ellipse at center, rgba(0,0,0,0.62) 0%, rgba(0,0,0,0) 72%)',
          filter: 'blur(18px)',
        }}
      />

      {/* Outer Metallic Titanium / Forest-Obsidian Chassis */}
      <div
        style={{
          width: outerWidth,
          height: outerHeight,
          borderRadius: 56,
          padding: bezelPadding,
          background:
            'linear-gradient(145deg, #2B3B2B 0%, #101912 45%, #233324 100%)',
          boxShadow:
            '0 38px 90px rgba(0, 0, 0, 0.55), inset 0 0 0 2.5px rgba(255,255,255,0.22), inset 0 0 0 5px rgba(15, 23, 42, 0.9)',
          position: 'relative',
          boxSizing: 'border-box',
        }}
      >
        {/* Subtle side hardware buttons */}
        <div
          style={{
            position: 'absolute',
            right: -4,
            top: 230,
            width: 4,
            height: 82,
            borderRadius: '0 3px 3px 0',
            backgroundColor: '#3B4D3C',
          }}
        />
        <div
          style={{
            position: 'absolute',
            left: -4,
            top: 195,
            width: 4,
            height: 58,
            borderRadius: '3px 0 0 3px',
            backgroundColor: '#3B4D3C',
          }}
        />
        <div
          style={{
            position: 'absolute',
            left: -4,
            top: 270,
            width: 4,
            height: 58,
            borderRadius: '3px 0 0 3px',
            backgroundColor: '#3B4D3C',
          }}
        />

        {/* Inner Display Screen */}
        <div
          style={{
            width: screenWidth,
            height: screenHeight,
            borderRadius: 43,
            overflow: 'hidden',
            backgroundColor: '#0E190C',
            position: 'relative',
          }}
        >
          <OffthreadVideo
            src={staticFile('demo.mp4')}
            muted
            style={{
              width: '100%',
              height: '100%',
              objectFit: 'cover',
              display: 'block',
            }}
          />

          {/* Subtle Dynamic Island / Front Camera Notch */}
          <div
            style={{
              position: 'absolute',
              top: 10,
              left: '50%',
              transform: 'translateX(-50%)',
              width: 86,
              height: 18,
              borderRadius: 999,
              backgroundColor: 'rgba(10, 14, 12, 0.9)',
              boxShadow: 'inset 0 0 0 1px rgba(255,255,255,0.08)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'flex-end',
              paddingRight: 7,
            }}
          >
            <div
              style={{
                width: 7,
                height: 7,
                borderRadius: '50%',
                background: 'radial-gradient(circle, #3B82F6 0%, #0F172A 70%)',
              }}
            />
          </div>

          {/* Subtle Specular Glass Reflection Sweep */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              pointerEvents: 'none',
              background: `linear-gradient(112deg, transparent ${sheenOffsetPx - 18}%, rgba(255,255,255,0.14) ${sheenOffsetPx}%, transparent ${sheenOffsetPx + 18}%)`,
            }}
          />
        </div>
      </div>
    </div>
  );
};

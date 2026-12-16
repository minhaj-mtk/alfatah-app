import React from 'react';
import {AbsoluteFill, Sequence} from 'remotion';
import {DynamicIntro} from './components/DynamicIntro';
import {FeatureShowcase} from './components/FeatureShowcase';
import {OutroScene} from './components/OutroScene';
import {COLORS, TIMING} from './theme';

export const AlFatahLaunchPromo: React.FC = () => {
  return (
    <AbsoluteFill style={{backgroundColor: COLORS.forestFooter}}>
      {/* Act 2: Smartphone Feature Showcase (underneath Intro & Outro overlaps for seamless transitions) */}
      <Sequence
        from={TIMING.showcaseStart}
        durationInFrames={TIMING.showcaseDuration}
      >
        <FeatureShowcase />
      </Sequence>

      {/* Act 1: Dynamic Brand & Purpose Intro */}
      <Sequence from={0} durationInFrames={TIMING.introEnd}>
        <DynamicIntro />
      </Sequence>

      {/* Act 3: Official Brand Logo, Strong CTA & Clean Fade-out */}
      <Sequence
        from={TIMING.outroStart}
        durationInFrames={TIMING.outroDuration}
      >
        <OutroScene />
      </Sequence>
    </AbsoluteFill>
  );
};

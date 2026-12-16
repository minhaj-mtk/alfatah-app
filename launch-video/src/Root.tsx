import React from 'react';
import {Composition} from 'remotion';
import {AlFatahLaunchPromo} from './AlFatahLaunchPromo';
import {
  TOTAL_DURATION_FRAMES,
  VIDEO_FPS,
  VIDEO_HEIGHT,
  VIDEO_WIDTH,
} from './theme';

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="AlFatahLaunchPromo"
        component={AlFatahLaunchPromo}
        durationInFrames={TOTAL_DURATION_FRAMES}
        fps={VIDEO_FPS}
        width={VIDEO_WIDTH}
        height={VIDEO_HEIGHT}
      />
    </>
  );
};

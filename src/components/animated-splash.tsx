import { Image } from 'expo-image';
import * as SplashScreen from 'expo-splash-screen';
import { useEffect, useRef, useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import Animated, {
  Easing,
  useAnimatedStyle,
  useReducedMotion,
  useSharedValue,
  withDelay,
  withSequence,
  withTiming,
} from 'react-native-reanimated';
import { scheduleOnRN } from 'react-native-worklets';

/** Must match `backgroundColor` of the expo-splash-screen plugin in app.json. */
export const SPLASH_BACKGROUND = '#FFFFFF';

const LOGO_SIZE = 220;
const BRAND_GREEN = '#3F8A3A';
const BRAND_GOLD = '#D9A62E';

const HOLD_MS = 900; // how long the finished logo stays on screen
const EXIT_MS = 520; // overlay fade into the home screen

const POP_MS = 650; // logo pop-in
const easeOut = Easing.bezier(0.22, 1, 0.36, 1);
// Gentle overshoot (~6%) instead of a spring, so the pop is the same on every launch.
const popEase = Easing.bezier(0.34, 1.35, 0.64, 1);

/**
 * Full-screen overlay shown on top of the app at launch:
 * 1. native splash (plain background) hides with no visible jump,
 * 2. the logo pops in with a spring and a gold ring pulses out,
 * 3. app name and tagline slide up,
 * 4. the overlay fades and the logo zooms through, revealing the home screen.
 */
export function AnimatedSplash() {
  const [visible, setVisible] = useState(true);
  const reduceMotion = useReducedMotion();

  const started = useRef(false);
  const ready = useRef({ layout: false, image: false });

  const logoScale = useSharedValue(0.6);
  const logoOpacity = useSharedValue(0);
  const ringScale = useSharedValue(0.6);
  const ringOpacity = useSharedValue(0);
  const textProgress = useSharedValue(0);
  const overlayOpacity = useSharedValue(1);

  // Start only once, after the overlay is laid out AND the logo is decoded,
  // so the logo never appears half-way through its animation.
  const markReady = (key: 'layout' | 'image') => {
    ready.current[key] = true;
    if (key === 'layout') SplashScreen.hideAsync().catch(() => {});
    if (started.current || !ready.current.layout || !ready.current.image) return;
    started.current = true;
    // Let the home screen finish its first render before animating.
    requestAnimationFrame(() => requestAnimationFrame(start));
  };

  const start = () => {
    const finish = () => {
      'worklet';
      scheduleOnRN(setVisible, false);
    };

    if (reduceMotion) {
      logoScale.value = 1;
      logoOpacity.value = withTiming(1, { duration: 200 });
      textProgress.value = withTiming(1, { duration: 200 });
      overlayOpacity.value = withDelay(
        HOLD_MS,
        withTiming(0, { duration: 250 }, (done) => {
          if (done) finish();
        }),
      );
      return;
    }

    // 1. Pop the logo in.
    logoOpacity.value = withTiming(1, { duration: 300, easing: easeOut });
    logoScale.value = withSequence(
      withTiming(1, { duration: POP_MS, easing: popEase }),
      // 4. Gentle zoom-through as the overlay fades away.
      withDelay(HOLD_MS, withTiming(1.15, { duration: EXIT_MS, easing: Easing.inOut(Easing.cubic) })),
    );

    // 2. Ring pulse right behind the pop.
    ringOpacity.value = withDelay(
      250,
      withSequence(withTiming(0.5, { duration: 150 }), withTiming(0, { duration: 750, easing: easeOut })),
    );
    ringScale.value = withDelay(250, withTiming(1.7, { duration: 900, easing: easeOut }));

    // 3. Title + tagline.
    textProgress.value = withDelay(320, withTiming(1, { duration: 480, easing: easeOut }));

    // 4. Reveal the home screen.
    overlayOpacity.value = withDelay(
      POP_MS + HOLD_MS,
      withTiming(0, { duration: EXIT_MS, easing: Easing.inOut(Easing.quad) }, (done) => {
        if (done) finish();
      }),
    );
  };

  // Safety net: never let the splash trap the user if an animation callback is dropped.
  useEffect(() => {
    const t = setTimeout(() => setVisible(false), 6000);
    return () => clearTimeout(t);
  }, []);

  const overlayStyle = useAnimatedStyle(() => ({ opacity: overlayOpacity.value }));
  const logoStyle = useAnimatedStyle(() => ({
    opacity: logoOpacity.value,
    transform: [{ scale: logoScale.value }],
  }));
  const ringStyle = useAnimatedStyle(() => ({
    opacity: ringOpacity.value,
    transform: [{ scale: ringScale.value }],
  }));
  const textStyle = useAnimatedStyle(() => ({
    opacity: textProgress.value,
    transform: [{ translateY: (1 - textProgress.value) * 16 }],
  }));

  if (!visible) return null;

  return (
    <Animated.View
      pointerEvents="none"
      style={[styles.overlay, overlayStyle]}
      onLayout={() => markReady('layout')}
      accessibilityElementsHidden
      importantForAccessibility="no-hide-descendants">
      <View style={styles.logoWrap}>
        <Animated.View style={[styles.ring, ringStyle]} />
        <Animated.View style={logoStyle}>
          <Image
            source={require('@/assets/images/logo.png')}
            style={styles.logo}
            contentFit="contain"
            transition={0}
            onLoad={() => markReady('image')}
            onError={() => markReady('image')}
          />
        </Animated.View>
      </View>

      <Animated.View style={[styles.textWrap, textStyle]}>
        <Text style={styles.title}>FarmYerng</Text>
        <Text style={styles.tagline}>From our farms to your hands</Text>
      </Animated.View>
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  overlay: {
    ...StyleSheet.absoluteFill,
    backgroundColor: SPLASH_BACKGROUND,
    alignItems: 'center',
    justifyContent: 'center',
    zIndex: 1000,
  },
  logoWrap: {
    width: LOGO_SIZE,
    height: LOGO_SIZE,
    alignItems: 'center',
    justifyContent: 'center',
  },
  ring: {
    position: 'absolute',
    width: LOGO_SIZE,
    height: LOGO_SIZE,
    borderRadius: LOGO_SIZE / 2,
    borderWidth: 3,
    borderColor: BRAND_GOLD,
  },
  logo: {
    width: LOGO_SIZE,
    height: LOGO_SIZE,
  },
  textWrap: {
    marginTop: 28,
    alignItems: 'center',
  },
  title: {
    fontSize: 32,
    fontWeight: '800',
    color: BRAND_GREEN,
    letterSpacing: 0.5,
  },
  tagline: {
    marginTop: 6,
    fontSize: 15,
    fontWeight: '500',
    color: '#8A6A1F',
  },
});

// TopHop — Ads: Google's ads for web games (AdSense "H5 Games Ads", the Ad Placement API: adBreak / adConfig).
// Ads only ever play at a natural break: after a solo / co-op game ends (PLAY AGAIN or MENU). Never during a run, and
// never online (a race can't wait for one player's ad). Google decides how often an ad actually shows.
// Off until ADS_CLIENT is set to your AdSense publisher id (ca-pub-…) once AdSense has approved tophop.org.
'use strict';

const ADS_CLIENT = 'ca-pub-7211056990644207';   // TopHop's AdSense publisher id (the script tag itself is in index.html)
const ADS_TEST = false;         // true: Google shows test ads (for checking the placement before going live)
let adPlaying = false;          // an ad is on screen: the game ignores input and the sound is paused

window.adsbygoogle = window.adsbygoogle || [];
const adBreak = o => window.adsbygoogle.push(o), adConfig = o => window.adsbygoogle.push(o);
if (ADS_CLIENT && !document.querySelector('script[src*="adsbygoogle.js"]')) {   // (normally already in index.html's head)
  const s = document.createElement('script');
  s.async = true; s.crossOrigin = 'anonymous';
  s.src = 'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=' + ADS_CLIENT;
  s.setAttribute('data-ad-client', ADS_CLIENT);
  s.setAttribute('data-ad-frequency-hint', '120s');   // at most about one ad every two minutes
  if (ADS_TEST) s.setAttribute('data-adbreak-test', 'on');
  document.head.appendChild(s);
}
if (ADS_CLIENT) adConfig({ preloadAdBreaks: 'on', sound: 'on' });

// A natural break: maybe show an ad, then carry on with then() (straight away when there's no ad)
function adBreakThen(name, then) {
  if (!ADS_CLIENT) { then(); return; }
  let done = false, started = false;
  const go = () => { if (!done) { done = true; adPlaying = false; then(); } };
  // (if Google's script never answers — an ad blocker, no connection — carry on anyway; once an ad has started,
  // wait for it, but never more than a minute)
  setTimeout(() => { if (!started) go(); }, 1500);
  setTimeout(go, 60000);
  adBreak({
    type: 'next', name,
    beforeAd() { started = true; adPlaying = true; for (const k in keys) keys[k] = false; if (actx) actx.suspend().catch(() => {}); },
    afterAd() { adPlaying = false; if (actx && !muted) actx.resume().catch(() => {}); },
    adBreakDone() { go(); },
  });
}

import type { GoldieConfig } from "/Users/jatinbalani/.claude/plugins/cache/goldie/goldie/0.4.0/src/config.ts";

const APP_ROOT = "/Users/jatinbalani/Desktop/BeSpoke/BeSpokeApp";

const config: GoldieConfig = {
  appRoot: APP_ROOT,
  // Android only for now; goldie's type still asks for the iOS fields.
  appPath: "",
  bundleId: "in.bespokedesign.customer",

  android: {
    // Release build pointed at staging:
    //   flutter build apk --release --dart-define=API_URL=https://crm.bespokedesign.in
    //   cp build/app/outputs/flutter-apk/app-release.apk goldie/bespoke-staging.apk
    appPath: "bespoke-staging.apk",
    // Deliberately NOT the real id: goldie runs `adb uninstall <applicationId>` before
    // installing, which would wipe the sign-in. Sign-in now needs a real SMS code, so
    // sign the staging test account in by hand once on the emulator; with this id the
    // uninstall is a no-op and `adb install -r` keeps the session. Flows launch the
    // real package themselves.
    applicationId: "in.bespokedesign.customer.keep-session",
  },

  devices: ["pixel-10-pro"],
  locales: ["en-US"],
  appearance: "light",

  frame: { variant: "17-pro-silver" }, // iPhone art; the android tile uses the Pixel bezel

  theme: {
    background: "linear-gradient(165deg, #F3E3D8 0%, #FAF4EF 55%, #FFFFFF 100%)",
    headlineColor: "#2B1A12",
    subheadColor: "#7A5644",
    fontFamily: '"Merriweather", Georgia, serif',
    template: "editorial",
  },

  store: {
    name: "BeSpoke: Home Interiors",
    subtitle: { "en-US": "Home interiors, one designer" },
    developer: "BeSpoke Design",
    category: "House & Home",
    rating: 5.0,
    ratingCount: "New",
    ageRating: "3+",
    price: "Free",
    description: {
      "en-US":
        "Your home, thoughtfully designed. Share a 2-minute brief and BeSpoke matches you with a verified designer near you, who stays with your project from the first sketch to handover.\n\nTalk to a live designer, follow your brief, specs, quotations and site visits in one workspace, and browse modular wardrobes and kitchens, a curated material library and home décor.",
    },
  },

  scenes: [
    {
      kind: "screenshot",
      id: "home",
      flow: "store-01-home",
      headline: { "en-US": "Your home, thoughtfully designed" },
      subhead: { "en-US": "Share a 2-minute brief. Get matched with a verified designer." },
    },
    {
      kind: "screenshot",
      id: "my-designs",
      flow: "store-02-my-designs",
      headline: { "en-US": "One designer, start to finish" },
      subhead: { "en-US": "Your studio, brief, specs and quotes in one workspace." },
    },
    {
      kind: "screenshot",
      id: "live-designers",
      flow: "store-03-live-designers",
      headline: { "en-US": "Talk to a designer now" },
      subhead: { "en-US": "Ring designers near you. The first to pick up calls you." },
    },
    {
      kind: "screenshot",
      id: "modular",
      flow: "store-04-modular",
      headline: { "en-US": "Modular, made to fit" },
      subhead: { "en-US": "Wardrobes, kitchens and storage for every room." },
    },
    {
      kind: "screenshot",
      id: "materials",
      flow: "store-05-materials",
      headline: { "en-US": "Every material, curated" },
      subhead: { "en-US": "Plyboards, hardware, stone and more in one library." },
    },
  ],
};

export default config;

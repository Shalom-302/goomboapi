// The brand, in one place (BRAND_NAME on the API covers the WhatsApp messages).
export const BRAND = {
    name: "GOOMBO",
    tagline: "Les petits bara sont ici.",
    // Where to get the Android app: the APK served by this site
    // (public/telecharger/goombo.apk), or a Play Store page set at build time.
    downloadUrl: process.env.NEXT_PUBLIC_APP_DOWNLOAD_URL || "/telecharger/goombo.apk",
};

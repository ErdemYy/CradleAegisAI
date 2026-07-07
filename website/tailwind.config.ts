import type { Config } from "tailwindcss";

const config: Config = {
  content: [
    "./app/**/*.{js,ts,jsx,tsx,mdx}",
    "./components/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      colors: {
        obsidian: "#000000",
        eigengrau: "#0A0A0C",
        emerald: "#00BFA5",
        cyanic: "#8A9BB2",
        amethyst: "#FFAB00",
        distress: "#FF1744",
        gold: "#FFAB00",
        platinum: "#FFFFFF",
        slate: "#8A9BB2",
      },
      boxShadow: {
        emerald: "0 0 44px rgba(0,191,165,0.20)",
        cyan: "0 0 34px rgba(138,155,178,0.16)",
        gold: "0 0 32px rgba(255,171,0,0.20)",
      },
      backgroundImage: {
        "metal-text":
          "linear-gradient(110deg,rgba(255,255,255,0.96) 0%,#d7fff8 34%,#8A9BB2 56%,rgba(255,255,255,0.92) 82%,#00BFA5 100%)",
      },
    },
  },
  plugins: [],
};

export default config;

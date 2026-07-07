"use client";

import dynamic from "next/dynamic";
import { motion } from "framer-motion";
import type { Variants } from "framer-motion";
import {
  Activity,
  Baby,
  BrainCircuit,
  Building2,
  HeartPulse,
  LockKeyhole,
  Network,
  ShieldCheck,
  Sparkles,
} from "lucide-react";
import { ClinicalDemoForm } from "@/components/clinical-demo-form";
import { TelemetryChart } from "@/components/telemetry-chart";

const HolographicFaceScene = dynamic(
  () =>
    import("@/components/holographic-face-scene").then(
      (mod) => mod.HolographicFaceScene,
    ),
  {
    ssr: false,
    loading: () => (
      <div className="absolute inset-0 bg-[radial-gradient(circle_at_center,rgba(0,191,165,0.10),transparent_36rem)]" />
    ),
  },
);

const premiumEase = [0.22, 1, 0.36, 1] as const;

const reveal: Variants = {
  hidden: { opacity: 0, y: 34, filter: "blur(10px)" },
  visible: {
    opacity: 1,
    y: 0,
    filter: "blur(0px)",
    transition: { duration: 0.75, ease: premiumEase },
  },
};

export function LandingPage() {
  return (
    <main className="min-h-screen overflow-hidden bg-obsidian text-platinum">
      <HeroSection />
      <TechnologySection />
      <TelemetrySection />
      <ContactSection />
    </main>
  );
}

function HeroSection() {
  return (
    <section className="relative min-h-[92svh] border-b border-white/5">
      <HolographicFaceScene />
      <div className="mesh-grid pointer-events-none absolute inset-0 opacity-35 [mask-image:linear-gradient(to_bottom,black,transparent_86%)]" />
      <div className="pointer-events-none absolute inset-0 bg-[radial-gradient(circle_at_center,transparent_0%,rgba(0,0,0,0.10)_42%,rgba(0,0,0,0.82)_88%)]" />
      <nav className="relative z-10 mx-auto flex max-w-7xl items-center justify-between px-6 py-6">
        <div className="glass-rim flex items-center gap-3 rounded-full border border-white/5 bg-white/[0.02] px-5 py-3 shadow-2xl shadow-black/50 backdrop-blur-2xl">
          <span className="grid h-9 w-9 place-items-center rounded-full bg-white/[0.02] shadow-emerald">
            <Baby className="h-5 w-5 text-emerald" />
          </span>
          <span className="text-sm font-semibold tracking-[0.18em] text-platinum/90">
            CradleAegis AI
          </span>
        </div>
        <a
          className="hidden rounded-full border border-emerald/25 bg-white/[0.02] px-5 py-3 text-xs font-semibold uppercase tracking-[0.18em] text-emerald shadow-2xl shadow-black/50 backdrop-blur-2xl transition duration-500 ease-out hover:border-emerald/55 hover:shadow-emerald md:inline-flex"
          href="#clinical-demo"
        >
          Request Demo
        </a>
      </nav>
      <div className="relative z-10 mx-auto flex min-h-[calc(92svh-104px)] max-w-7xl items-center px-6 pb-20 pt-10">
        <motion.div
          animate="visible"
          className="max-w-5xl"
          initial="hidden"
          variants={reveal}
        >
          <div className="glass-rim mb-8 inline-flex items-center gap-3 rounded-full border border-white/5 bg-white/[0.02] px-5 py-2.5 text-xs font-semibold uppercase tracking-[0.24em] text-emerald shadow-2xl shadow-black/50 backdrop-blur-2xl">
            <Sparkles className="h-4 w-4" />
            Real-Time Neonatal Intelligence
          </div>
          <h1 className="max-w-5xl bg-metal-text bg-clip-text font-[var(--font-space)] text-5xl font-semibold leading-[0.92] tracking-normal text-transparent sm:text-7xl lg:text-8xl">
            Silent Distress.
            <br />
            Detected in Real-Time.
          </h1>
          <p className="mt-8 max-w-2xl text-base leading-8 text-slate/70 sm:text-lg">
            CradleAegis AI translates contactless micro-mimics, rPPG pulse
            signals and smart NICU events into a live clinical telemetry layer.
            No attached sensors. No frozen camera pipeline. Just signal.
          </p>
          <div className="mt-10 flex flex-col gap-4 sm:flex-row">
            <a
              className="glass-rim rounded-full border border-emerald/25 bg-white/[0.02] px-7 py-4 text-center text-sm font-semibold uppercase tracking-[0.18em] text-platinum/90 shadow-2xl shadow-black/50 backdrop-blur-2xl transition duration-500 ease-out hover:border-emerald/55 hover:shadow-emerald"
              href="#clinical-demo"
            >
              Request Clinical Demo
            </a>
            <a
              className="rounded-full border border-white/5 bg-white/[0.02] px-7 py-4 text-center text-sm font-semibold uppercase tracking-[0.18em] text-slate/80 shadow-2xl shadow-black/50 backdrop-blur-2xl transition duration-500 ease-out hover:border-white/15"
              href="#architecture"
            >
              Explore Architecture
            </a>
          </div>
        </motion.div>
      </div>
      <div className="pointer-events-none absolute bottom-0 left-1/2 z-10 h-16 w-px -translate-x-1/2 bg-gradient-to-b from-emerald/70 to-transparent" />
    </section>
  );
}

function TechnologySection() {
  return (
    <section
      className="relative mx-auto max-w-7xl px-6 py-24 sm:py-32"
      id="architecture"
    >
      <motion.div
        initial="hidden"
        variants={reveal}
        viewport={{ once: true, margin: "-80px" }}
        whileInView="visible"
      >
        <div className="mb-5 flex items-center gap-3 text-sm font-semibold uppercase tracking-[0.24em] text-emerald">
          <BrainCircuit className="h-5 w-5" />
          Platform Architecture
        </div>
        <h2 className="max-w-3xl font-[var(--font-space)] text-4xl font-semibold leading-tight text-platinum/90 sm:text-6xl">
          A clinical signal stack wrapped in Vision-grade glass.
        </h2>
      </motion.div>
      <div className="mt-12 grid auto-rows-[minmax(220px,auto)] grid-cols-1 gap-5 lg:grid-cols-4">
        <BentoCard className="lg:col-span-2 lg:row-span-2" delay={0.05}>
          <div className="flex h-full flex-col justify-between">
            <div>
              <IconOrb icon={<Activity className="h-6 w-6" />} />
              <h3 className="mt-6 text-2xl font-semibold text-platinum/90">
                NFACS Motoru
              </h3>
              <p className="mt-4 max-w-xl text-sm leading-7 text-slate/70">
                MediaPipe Face Mesh üzerinden 478 sentetik ve canlı landmark
                okunur; AU4, AU6 ve AU9/AU25 mikro-mimikleri CDI skoruna
                dönüştürülür.
              </p>
            </div>
            <div className="mt-8 grid grid-cols-3 gap-3">
              {["478", "15 FPS", "<60 ms"].map((item, index) => (
                <div
                  className="rounded-2xl border border-white/5 bg-white/[0.02] p-5 shadow-2xl shadow-black/50"
                  key={item}
                >
                  <div className="tabular-luxe font-[var(--font-space)] text-2xl font-semibold text-emerald">
                    {item}
                  </div>
                  <div className="mt-1 text-[0.68rem] uppercase tracking-[0.18em] text-slate/60">
                    {["SYNTH", "Stream", "Loop"][index]}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </BentoCard>
        <BentoCard className="lg:col-span-2" delay={0.12}>
          <IconOrb icon={<HeartPulse className="h-6 w-6" />} tone="cyan" />
          <h3 className="mt-6 text-2xl font-semibold text-platinum/90">
            rPPG Sensörü
          </h3>
          <p className="mt-4 text-sm leading-7 text-slate/70">
            Alın ve yanak ROI’lerinden yeşil kanal zaman serisi alınır, 0.75-3.0
            Hz bandpass ile temassız BPM çıkarılır.
          </p>
          <PulseStrip />
        </BentoCard>
        <BentoCard delay={0.18}>
          <div className="flex items-start justify-between gap-4">
            <IconOrb icon={<LockKeyhole className="h-6 w-6" />} tone="gold" />
            <div className="rounded-full border border-gold/25 bg-white/[0.02] px-3 py-1 text-[0.66rem] font-semibold uppercase tracking-[0.2em] text-gold shadow-2xl shadow-black/50">
              Edge AI
            </div>
          </div>
          <h3 className="mt-6 text-2xl font-semibold text-platinum/90">
            HIPAA/KVKK Privacy Posture
          </h3>
          <p className="mt-4 text-sm leading-7 text-slate/70">
            Ham görüntüler varsayılan olarak diske yazılmaz; pipeline RAM-only
            çalışır ve klinik raporda sadece özet sinyaller tutulur.
          </p>
          <div className="mt-7 grid place-items-center">
            <div className="relative grid h-24 w-24 place-items-center rounded-full border border-gold/25 bg-white/[0.02] shadow-gold">
              <ShieldCheck className="h-10 w-10 text-gold" />
              <span className="absolute inset-0 animate-ping rounded-full border border-gold/20" />
            </div>
          </div>
        </BentoCard>
        <BentoCard delay={0.24}>
          <IconOrb icon={<Network className="h-6 w-6" />} />
          <h3 className="mt-6 text-2xl font-semibold text-platinum/90">
            Multi-Pod NICU
          </h3>
          <p className="mt-4 text-sm leading-7 text-slate/70">
            Tek bir komuta ekranında gerçek kamera pod’u ve sentetik pod’lar
            izlenir; CDI 80+ olduğunda otonom odaklanma tetiklenir.
          </p>
          <MiniWardMockup />
        </BentoCard>
      </div>
    </section>
  );
}

function TelemetrySection() {
  return (
    <section className="relative border-y border-white/5 bg-white/[0.012] px-6 py-24 sm:py-32">
      <div className="absolute inset-0 mesh-grid opacity-20" />
      <div className="relative mx-auto grid max-w-7xl gap-10 lg:grid-cols-[0.84fr_1.16fr] lg:items-center">
        <motion.div
          initial="hidden"
          variants={reveal}
          viewport={{ once: true, margin: "-80px" }}
          whileInView="visible"
        >
          <div className="mb-5 flex items-center gap-3 text-sm font-semibold uppercase tracking-[0.24em] text-emerald">
            <Activity className="h-5 w-5" />
            Interactive Telemetry Demo
          </div>
          <h2 className="font-[var(--font-space)] text-4xl font-semibold leading-tight text-platinum/90 sm:text-6xl">
            Smart annotations, visible at clinical speed.
          </h2>
          <p className="mt-6 text-sm leading-7 text-slate/70 sm:text-base">
            Hover the distress curve. Golden event markers reveal the same
            annotation layer used by the live AI pipeline: AU6 squeeze, Deep
            Spasm and Crying Crisis events.
          </p>
        </motion.div>
        <motion.div
          className="glass-rim rounded-[2rem] border border-white/5 bg-white/[0.02] p-6 shadow-2xl shadow-black/50 backdrop-blur-2xl sm:p-8"
          initial="hidden"
          variants={reveal}
          viewport={{ once: true, margin: "-80px" }}
          whileInView="visible"
        >
          <div className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <div className="text-xs font-semibold uppercase tracking-[0.24em] text-slate/60">
                Distress Curve
              </div>
              <div className="mt-1 font-[var(--font-space)] text-3xl font-semibold text-platinum/90">
                CDI / Session Signal
              </div>
            </div>
            <div className="rounded-full border border-gold/25 bg-white/[0.02] px-4 py-2 text-xs font-semibold uppercase tracking-[0.18em] text-gold shadow-2xl shadow-black/50">
              Smart Events
            </div>
          </div>
          <TelemetryChart />
        </motion.div>
      </div>
    </section>
  );
}

function ContactSection() {
  return (
    <section
      className="relative mx-auto grid max-w-7xl gap-10 px-6 py-24 sm:py-32 lg:grid-cols-[0.92fr_1.08fr] lg:items-center"
      id="clinical-demo"
    >
      <motion.div
        initial="hidden"
        variants={reveal}
        viewport={{ once: true, margin: "-80px" }}
        whileInView="visible"
      >
        <div className="mb-5 flex items-center gap-3 text-sm font-semibold uppercase tracking-[0.24em] text-emerald">
          <Building2 className="h-5 w-5" />
          Institutional Access
        </div>
        <h2 className="font-[var(--font-space)] text-4xl font-semibold leading-tight text-platinum/90 sm:text-6xl">
          Partner with the next NICU signal layer.
        </h2>
        <p className="mt-6 text-sm leading-7 text-slate/70 sm:text-base">
          Request a clinical demo for research, NICU workflow evaluation or
          investment diligence. The portal keeps the first interaction as
          privacy-forward as the product itself.
        </p>
      </motion.div>
      <motion.div
        className="glass-rim rounded-[2rem] border border-white/5 bg-white/[0.02] p-6 shadow-2xl shadow-black/50 backdrop-blur-2xl sm:p-8"
        initial="hidden"
        variants={reveal}
        viewport={{ once: true, margin: "-80px" }}
        whileInView="visible"
      >
        <ClinicalDemoForm />
      </motion.div>
    </section>
  );
}

function BentoCard({
  children,
  className = "",
  delay = 0,
}: {
  children: React.ReactNode;
  className?: string;
  delay?: number;
}) {
  return (
    <motion.article
      className={`glass-rim rounded-[2rem] border border-white/5 bg-white/[0.02] p-6 shadow-2xl shadow-black/50 backdrop-blur-2xl sm:p-8 ${className}`}
      initial="hidden"
      variants={{
        hidden: reveal.hidden,
        visible: {
          ...reveal.visible,
          transition: { duration: 0.72, delay, ease: premiumEase },
        },
      }}
      viewport={{ once: true, margin: "-80px" }}
      whileInView="visible"
    >
      {children}
    </motion.article>
  );
}

function IconOrb({
  icon,
  tone = "emerald",
}: {
  icon: React.ReactNode;
  tone?: "emerald" | "cyan" | "gold";
}) {
  const styles = {
    emerald: "border-emerald/25 bg-white/[0.02] text-emerald shadow-emerald",
    cyan: "border-white/5 bg-white/[0.02] text-slate shadow-2xl shadow-black/50",
    gold: "border-gold/25 bg-white/[0.02] text-gold shadow-gold",
  };

  return (
    <div
      className={`grid h-14 w-14 place-items-center rounded-2xl border ${styles[tone]}`}
    >
      {icon}
    </div>
  );
}

function PulseStrip() {
  return (
    <div className="mt-8 flex h-16 items-center gap-1 overflow-hidden rounded-2xl border border-white/5 bg-white/[0.02] px-4 shadow-2xl shadow-black/50">
      {Array.from({ length: 34 }, (_, index) => {
        const height = Math.round(
          18 + Math.abs(Math.sin(index * 0.62) * Math.cos(index * 0.19)) * 38,
        );
        return (
          <span
            className="w-1.5 rounded-full bg-gradient-to-t from-emerald/70 to-platinum/70 shadow-emerald"
            key={index}
            style={{ height }}
          />
        );
      })}
    </div>
  );
}

function MiniWardMockup() {
  const pods = [
    ["Alpha", 43, "emerald"],
    ["Beta", 84, "distress"],
    ["Gamma", 51, "amethyst"],
    ["Delta", 28, "emerald"],
  ] as const;

  return (
    <div className="mt-7 grid grid-cols-2 gap-2">
      {pods.map(([name, score, color]) => (
        <div
          className="rounded-2xl border border-white/5 bg-white/[0.02] p-3 shadow-2xl shadow-black/50"
          key={name}
        >
          <div className="flex items-center justify-between text-[0.66rem] uppercase tracking-[0.18em] text-slate/60">
            <span>{name}</span>
            <span
              className={
                color === "distress" ? "text-distress" : "text-emerald"
              }
            >
              {score}
            </span>
          </div>
          <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-white/10">
            <div
              className={
                color === "distress"
                  ? "h-full bg-distress"
                  : color === "amethyst"
                    ? "h-full bg-amethyst"
                    : "h-full bg-emerald"
              }
              style={{ width: `${score}%` }}
            />
          </div>
        </div>
      ))}
    </div>
  );
}

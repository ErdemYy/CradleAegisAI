"use client";

import { FormEvent, useState } from "react";
import { CheckCircle2, SendHorizonal } from "lucide-react";

const institutionTypes = [
  "Üniversite Hastanesi",
  "NICU Araştırmacısı",
  "Melek Yatırımcı",
  "Diğer",
];

export function ClinicalDemoForm() {
  const [submitting, setSubmitting] = useState(false);
  const [submitted, setSubmitted] = useState(false);

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSubmitting(true);
    setSubmitted(false);
    window.setTimeout(() => {
      setSubmitting(false);
      setSubmitted(true);
    }, 1200);
  }

  return (
    <form onSubmit={submit} className="grid gap-4">
      <div className="grid gap-4 md:grid-cols-2">
        <label className="group grid gap-2">
          <span className="text-xs font-semibold uppercase tracking-[0.22em] text-slate/60">
            Ad Soyad
          </span>
          <input
            required
            className="rounded-2xl border border-white/5 bg-white/[0.02] px-5 py-4 text-sm text-platinum/90 shadow-2xl shadow-black/50 outline-none backdrop-blur-2xl transition duration-500 ease-out placeholder:text-slate/40 focus:border-emerald/50 focus:shadow-emerald"
            placeholder="Dr. Ayşe Kaya"
            type="text"
          />
        </label>
        <label className="group grid gap-2">
          <span className="text-xs font-semibold uppercase tracking-[0.22em] text-slate/60">
            Kurumsal E-posta
          </span>
          <input
            required
            className="rounded-2xl border border-white/5 bg-white/[0.02] px-5 py-4 text-sm text-platinum/90 shadow-2xl shadow-black/50 outline-none backdrop-blur-2xl transition duration-500 ease-out placeholder:text-slate/40 focus:border-emerald/50 focus:shadow-emerald"
            placeholder="name@hospital.edu"
            type="email"
          />
        </label>
      </div>
      <label className="group grid gap-2">
        <span className="text-xs font-semibold uppercase tracking-[0.22em] text-slate/60">
          Kurum Tipi
        </span>
        <select
          required
          className="rounded-2xl border border-white/5 bg-eigengrau px-5 py-4 text-sm text-platinum/90 shadow-2xl shadow-black/50 outline-none backdrop-blur-2xl transition duration-500 ease-out focus:border-emerald/50 focus:shadow-emerald"
          defaultValue=""
        >
          <option value="" disabled>
            Klinik profil seçin
          </option>
          {institutionTypes.map((type) => (
            <option key={type} value={type}>
              {type}
            </option>
          ))}
        </select>
      </label>
      <button
        className="group relative mt-2 overflow-hidden rounded-2xl border border-emerald/25 bg-white/[0.02] px-6 py-4 text-left text-sm font-semibold uppercase tracking-[0.18em] text-platinum/90 shadow-2xl shadow-black/50 transition duration-500 ease-out hover:border-emerald/55 hover:shadow-emerald disabled:cursor-wait"
        disabled={submitting}
        type="submit"
      >
        <span className="relative z-10 flex items-center justify-between gap-4">
          {submitting ? "Secure Uplink" : "Request Clinical Demo"}
          <SendHorizonal className="h-5 w-5 text-emerald" />
        </span>
        <span
          className={`absolute inset-y-0 w-1/2 bg-gradient-to-r from-transparent via-emerald/55 to-transparent blur-sm ${
            submitting ? "animate-uplink" : "-left-2/3"
          }`}
        />
      </button>
      {submitted ? (
        <div className="glass-rim flex items-center gap-3 rounded-2xl border border-emerald/25 bg-white/[0.02] p-4 text-sm font-semibold text-emerald shadow-2xl shadow-black/50 backdrop-blur-2xl">
          <CheckCircle2 className="h-5 w-5" />
          Talebiniz Şifrelenerek İletildi
        </div>
      ) : null}
      <style jsx>{`
        @keyframes uplink {
          0% {
            left: -65%;
          }
          100% {
            left: 120%;
          }
        }

        .animate-uplink {
          animation: uplink 1.15s cubic-bezier(0.22, 1, 0.36, 1) infinite;
        }
      `}</style>
    </form>
  );
}

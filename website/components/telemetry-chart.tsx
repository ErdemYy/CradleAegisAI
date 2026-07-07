"use client";

import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

type TelemetrySample = {
  t: string;
  cdi: number;
  bpm: number;
  event?: string;
  detail?: string;
};

const samples: TelemetrySample[] = [
  { t: "00:00", cdi: 18, bpm: 121 },
  { t: "00:20", cdi: 24, bpm: 124 },
  { t: "00:40", cdi: 37, bpm: 128 },
  {
    t: "01:00",
    cdi: 48,
    bpm: 132,
    event: "AU6",
    detail: "AU6 - Göz Kısma Tespit Edildi",
  },
  { t: "01:20", cdi: 41, bpm: 129 },
  { t: "01:40", cdi: 62, bpm: 142 },
  {
    t: "02:00",
    cdi: 76,
    bpm: 151,
    event: "Deep Spasm",
    detail: "Deep Spasm - Ani mikro-mimik sıçraması",
  },
  { t: "02:20", cdi: 58, bpm: 139 },
  { t: "02:40", cdi: 35, bpm: 126 },
  {
    t: "03:00",
    cdi: 82,
    bpm: 156,
    event: "Crying Crisis",
    detail: "Crying Crisis - 3 sn+ açık ağız paterni",
  },
  { t: "03:20", cdi: 54, bpm: 138 },
  { t: "03:40", cdi: 28, bpm: 124 },
];

function EventTooltip({
  active,
  payload,
}: {
  active?: boolean;
  payload?: Array<{ payload: TelemetrySample }>;
}) {
  if (!active || !payload?.length) {
    return null;
  }

  const point = payload[0].payload;
  return (
    <div className="glass-rim max-w-[17rem] rounded-2xl border border-white/5 bg-white/[0.02] p-5 shadow-2xl shadow-black/50 backdrop-blur-2xl">
      <div className="text-xs uppercase tracking-[0.28em] text-gold">
        {point.event ?? "Clinical Telemetry"}
      </div>
      <div className="mt-2 text-sm font-semibold text-platinum">
        {point.detail ?? `CDI ${point.cdi} / BPM ${point.bpm}`}
      </div>
      <div className="mt-2 flex gap-3 text-xs text-slate/70">
        <span>{point.t}</span>
        <span>CDI {point.cdi}</span>
        <span>BPM {point.bpm}</span>
      </div>
    </div>
  );
}

export function TelemetryChart() {
  return (
    <div className="h-[340px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart
          data={samples}
          margin={{ top: 18, right: 18, left: -18, bottom: 4 }}
        >
          <defs>
            <linearGradient id="cdiStroke" x1="0" y1="1" x2="0" y2="0">
              <stop offset="0%" stopColor="#00BFA5" />
              <stop offset="46%" stopColor="#FFAB00" />
              <stop offset="78%" stopColor="#FF1744" />
            </linearGradient>
            <linearGradient id="cdiFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#FF1744" stopOpacity={0.18} />
              <stop offset="52%" stopColor="#FFAB00" stopOpacity={0.08} />
              <stop offset="100%" stopColor="#00BFA5" stopOpacity={0.018} />
            </linearGradient>
          </defs>
          <CartesianGrid
            stroke="rgba(138,155,178,0.10)"
            vertical={false}
            strokeDasharray="3 12"
          />
          <XAxis
            dataKey="t"
            axisLine={false}
            tickLine={false}
            tick={{ fill: "rgba(138,155,178,0.60)", fontSize: 11 }}
          />
          <YAxis
            domain={[0, 100]}
            axisLine={false}
            tickLine={false}
            tick={{ fill: "rgba(138,155,178,0.60)", fontSize: 11 }}
          />
          <Tooltip
            content={<EventTooltip />}
            cursor={{ stroke: "#FFAB00", strokeWidth: 1 }}
          />
          <Area
            type="monotone"
            dataKey="cdi"
            stroke="url(#cdiStroke)"
            strokeWidth={4}
            fill="url(#cdiFill)"
            activeDot={(props) => {
              const payload = props.payload as TelemetrySample;
              return (
                <circle
                  cx={props.cx}
                  cy={props.cy}
                  r={payload.event ? 7 : 4}
                  fill={payload.event ? "#FFAB00" : "#00BFA5"}
                  stroke={
                    payload.event
                      ? "rgba(255,171,0,0.32)"
                      : "rgba(0,191,165,0.22)"
                  }
                  strokeWidth={payload.event ? 7 : 3}
                />
              );
            }}
            dot={(props) => {
              const payload = props.payload as TelemetrySample;
              if (!payload.event) {
                return (
                  <circle
                    cx={props.cx}
                    cy={props.cy}
                    r={0}
                    fill="transparent"
                  />
                );
              }
              return (
                <circle
                  cx={props.cx}
                  cy={props.cy}
                  r={5}
                  fill="#FFAB00"
                  stroke="rgba(255,171,0,0.28)"
                  strokeWidth={7}
                />
              );
            }}
          />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

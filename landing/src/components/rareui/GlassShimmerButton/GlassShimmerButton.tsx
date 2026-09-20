'use client';

import type React from 'react';
import { cn } from '@/lib/utils';

interface GlassShimmerButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  children: React.ReactNode;
}

export function GlassShimmerButton({ children, className, ...props }: GlassShimmerButtonProps) {
  return (
    <button
      className={cn(
        'group relative inline-flex items-center justify-center overflow-hidden rounded-full',
        'border border-white/20 px-8 py-3.5',
        'text-base font-semibold text-white transition-all duration-300',
        'hover:scale-105 active:scale-95 cursor-pointer',
        'shadow-[0_0_25px_rgba(255,77,103,0.3)] backdrop-blur-md',
        'bg-gradient-to-r from-[#FF4D67] to-[#7C3AED]',
        className
      )}
      {...props}
    >
      {/* Shimmer Animation Element */}
      <div
        className="pointer-events-none absolute inset-0 -z-10 h-full w-full opacity-60 animate-[pulse_3s_ease-in-out_infinite]"
        style={{
          background:
            'linear-gradient(90deg, transparent 0%, rgba(255, 255, 255, 0.4) 50%, transparent 100%)',
        }}
      />

      {/* Static Glass Gloss Top */}
      <div className="absolute inset-x-0 top-0 h-px bg-gradient-to-r from-transparent via-white/50 to-transparent opacity-70" />

      {/* Static Glass Gloss Bottom */}
      <div className="absolute inset-x-0 bottom-0 h-px bg-gradient-to-r from-transparent via-white/20 to-transparent opacity-40" />

      {/* Content */}
      <span className="relative z-10 tracking-wide drop-shadow-sm flex items-center gap-2">{children}</span>

      {/* Local Glow on Hover */}
      <div className="absolute inset-0 -z-10 bg-white/20 opacity-0 transition-opacity duration-300 group-hover:opacity-100" />
    </button>
  );
}

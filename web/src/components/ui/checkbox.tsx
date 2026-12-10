import * as React from 'react';
import * as CheckboxPrimitive from '@radix-ui/react-checkbox';
import { Check } from 'lucide-react';
import { cn } from '@/lib/utils';

export const Checkbox: React.FC<{ checked: boolean; onChange: (v: boolean) => void; label: string; className?: string }> = ({ checked, onChange, label, className }) => (
  <label className={cn('flex items-center gap-2 text-sm', className)}>
    <CheckboxPrimitive.Root
      checked={checked}
      onCheckedChange={(v) => onChange(v === true)}
      className="peer size-4 shrink-0 rounded-[4px] border border-input data-[state=checked]:bg-primary data-[state=checked]:text-primary-foreground data-[state=checked]:border-primary"
    >
      <CheckboxPrimitive.Indicator className="flex items-center justify-center"><Check className="size-3.5" /></CheckboxPrimitive.Indicator>
    </CheckboxPrimitive.Root>
    {label}
  </label>
);

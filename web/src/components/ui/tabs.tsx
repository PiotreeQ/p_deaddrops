import * as React from 'react';
import * as TabsPrimitive from '@radix-ui/react-tabs';
import { cn } from '@/lib/utils';

export const Tabs = TabsPrimitive.Root;

export const TabsList = React.forwardRef<React.ElementRef<typeof TabsPrimitive.List>, React.ComponentPropsWithoutRef<typeof TabsPrimitive.List>>(
  ({ className, ...props }, ref) => (
    <TabsPrimitive.List ref={ref} className={cn('inline-flex h-9 items-center rounded-lg bg-muted p-1 text-muted-foreground', className)} {...props} />
  ),
);
TabsList.displayName = 'TabsList';

export const TabsTrigger = React.forwardRef<React.ElementRef<typeof TabsPrimitive.Trigger>, React.ComponentPropsWithoutRef<typeof TabsPrimitive.Trigger>>(
  ({ className, ...props }, ref) => (
    <TabsPrimitive.Trigger
      ref={ref}
      className={cn(
        'inline-flex h-full items-center justify-center whitespace-nowrap rounded-md border border-transparent px-3 text-sm font-medium transition-colors data-[state=active]:border-input data-[state=active]:bg-background data-[state=active]:text-foreground',
        className,
      )}
      {...props}
    />
  ),
);
TabsTrigger.displayName = 'TabsTrigger';

export const TabsContent = TabsPrimitive.Content;

/** Segmented choice without panels: value + onChange */
export const Segmented: React.FC<{ value: string; onChange: (v: string) => void; options: { value: string; label: React.ReactNode }[]; className?: string; itemClassName?: string }> = ({ value, onChange, options, className, itemClassName }) => (
  <Tabs value={value} onValueChange={onChange}>
    <TabsList className={className}>
      {options.map((o) => <TabsTrigger key={o.value} value={o.value} className={itemClassName}>{o.label}</TabsTrigger>)}
    </TabsList>
  </Tabs>
);

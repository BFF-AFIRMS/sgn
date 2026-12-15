import { ButtonHTMLAttributes } from 'react';

export type ButtonVariant = 'default' | 'default-sm' | 'primary' | 'primary-sm';

// Layout only: the appearance of a button, like that of an input, is defined once
// in treeimprovementbase.css (.btn, .btn-primary and .btn-sm), so React and
// Bootstrap buttons look the same.
const BASE_STYLES = 'btn tw:inline-flex tw:shrink-0 tw:cursor-pointer tw:items-center tw:justify-center tw:gap-2 tw:whitespace-nowrap tw:disabled:cursor-not-allowed tw:disabled:opacity-50 tw:aria-busy:cursor-progress tw:aria-disabled:cursor-not-allowed tw:aria-disabled:opacity-50 tw:motion-safe:active:translate-y-px';

const STYLES: Record<ButtonVariant, string> = {
    'default':    `${BASE_STYLES} tw:h-9`,
    'default-sm': `${BASE_STYLES} btn-sm tw:h-8`,
    'primary':    `${BASE_STYLES} btn-primary tw:h-9`,
    'primary-sm': `${BASE_STYLES} btn-primary btn-sm tw:h-8`
};

export interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
    variant?: ButtonVariant;
	ref?: React.Ref<HTMLButtonElement>;
}

export const Button = ({ children, variant = 'default', className = '', ...props }: ButtonProps) => {
    return (
        <button className={`${STYLES[variant]} ${className}`} {...props}>
            {children}
        </button>
    );
};
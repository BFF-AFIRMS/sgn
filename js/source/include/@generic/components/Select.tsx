// Layout only: the appearance of a select, like that of an input, is defined once
// in treeimprovementbase.css (input, select, textarea), so React and Bootstrap
// selects look the same.
const BASE_STYLES = 'tw:inline-flex tw:h-9 tw:shrink-0 tw:cursor-pointer tw:items-center tw:justify-center tw:gap-2 tw:whitespace-nowrap tw:disabled:cursor-not-allowed tw:disabled:opacity-50 tw:aria-busy:cursor-progress tw:aria-disabled:cursor-not-allowed tw:aria-disabled:opacity-50 tw:motion-safe:active:translate-y-px';

export const Select = ({ children, className = '', ...props }: React.SelectHTMLAttributes<HTMLSelectElement>) => (
	<select className={`${BASE_STYLES} ${className}`} {...props}>
		{children}
	</select>
);

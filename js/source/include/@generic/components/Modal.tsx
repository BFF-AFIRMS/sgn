import { useEffect, useId, useRef } from 'react';

import { lockScroll, unlockScroll } from '../utils/scrollLock';

/** Card width, mirroring Bootstrap's `.modal-sm` / default / `.modal-lg`. */
export type ModalSize = 'sm' | 'md' | 'lg';

export interface ModalProps {
	/**
	 * The desired open state. The parent owns it and the `<dialog>` mirrors it;
	 * the component itself never closes the dialog, so `show` is the only source
	 * of truth for whether it is open.
	 */
	show: boolean;

	/**
	 * Called when the user asks to close the dialog (Escape). Supplying it also
	 * renders the header's close button. Without it the dialog is not
	 * dismissable: Escape is swallowed.
	 */
	onDismiss?: () => void;

	/**
	 * Called after the dialog closes, however it closed: Escape, one of its own
	 * buttons, or `show` going false. Put work that applies to every close here;
	 * to react to one particular action, hook that button or `onDismiss`.
	 */
	onClose?: () => void;

	/** Heading text. Also supplies the dialog's accessible name. */
	title?: React.ReactNode;

	/** Accessible name for a dialog that has no visible heading. */
	label?: string;

	size?: ModalSize;

	/** Extra classes for the header, e.g. `text-center`. */
	headerClassName?: string;

	footer?: React.ReactNode;

	/** The id is placed on the `<dialog>` element itself. */
	id?: string;

	className?: string;

	children?: React.ReactNode;
}

const SIZES: Record<ModalSize, string> = {
	sm: 'modal-sm',
	md: '',
	lg: 'modal-lg',
};

/**
 * A modal dialog built on the native `<dialog>` element.
 *
 * The panel inside keeps Bootstrap's shared `.modal-dialog` / `.modal-content` /
 * `.modal-header` / `.modal-body` / `.modal-footer` rules, so a React dialog and
 * a jQuery dialog look the same; only the element and its backdrop are ours
 * (`dialog.bff-dialog` in treeimprovementbase.css).
 */
export const Modal: React.FC<ModalProps> = ({
	show,
	onDismiss,
	onClose,
	title,
	label,
	size = 'md',
	headerClassName,
	footer,
	id,
	className,
	children,
}) => {
	const ref = useRef<HTMLDialogElement>(null);
	const titleId = useId();

	// Mirror `show` onto the element. `showModal()` / `close()` are used instead
	// of setting the `open` attribute so the dialog is a real modal (top layer,
	// inert background) and emits its `close` event.
	useEffect(() => {
		const dialog = ref.current;
		if (!dialog) {
			return;
		}

		if (show && !dialog.open) {
			dialog.showModal();
		} else if (!show && dialog.open) {
			dialog.close();
		}
	}, [show]);

	// Hold the page scroll lock while the dialog is open, and release it if the
	// component unmounts while still open.
	useEffect(() => {
		if (!show) {
			return undefined;
		}

		lockScroll();
		return unlockScroll;
	}, [show]);

	// Escape would close the element by itself, leaving `show` stale. Prevent
	// the native close and let the parent handle it.
	const handleCancelRequest = (event: React.SyntheticEvent<HTMLDialogElement>) => {
		event.preventDefault();
		onDismiss?.();
	};

	const hasHeader = title !== undefined || onDismiss !== undefined;

	return (
		<dialog
			ref={ref}
			id={id}
			className={`bff-dialog ${className ?? ''}`}
			aria-labelledby={title !== undefined ? titleId : undefined}
			aria-label={title === undefined ? label : undefined}
			onCancel={handleCancelRequest}
			onClose={() => onClose?.()}
		>
			<div className={`modal-dialog ${SIZES[size]}`}>
				<div className="modal-content">
					{hasHeader && (
						<div className={`modal-header ${headerClassName ?? ''}`}>
							{onDismiss && (
								<button type="button" className="close" aria-label="Close" onClick={onDismiss}>
									&times;
								</button>
							)}
							{title !== undefined && (
								<h4 className="modal-title" id={titleId}>
									{title}
								</h4>
							)}
						</div>
					)}
					<div className="modal-body">{children}</div>
					{footer !== undefined && <div className="modal-footer">{footer}</div>}
				</div>
			</div>
		</dialog>
	);
};

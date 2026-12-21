/**
 * Reference-counted page scroll lock for open dialogs.
 *
 * `showModal()` makes the rest of the document inert, but without this utility
 * its scrollbar stays visible and draggable.
 * 
 * Every open dialog holds the lock and releases it when it closes, so stacking
 * a second dialog on top of the first can never unlock the page early.
 *
 * The lock is a class on <body> rather than an inline `overflow`, because
 * Bootstrap's modal plugin still saves and restores body inline styles for the
 * jQuery modals.
 */

/**
 * CSS class applied to the selected elements when the scroll is locked.
 */
const CSS_OPEN_CLASS = 'bff-dialog-open';

/**
 * CSS variable to store the scrollbar gutter width.
 */
const CSS_GUTTER_VAR = '--bff-dialog-gutter';

/**
 * Selectors for elements that should receive the scroll lock class.
 */
const SELECTORS = ['body', '.navbar-fixed-top'];

const measureScrollbarWidth = (): number => {
	const probe = document.createElement('div');
	probe.style.cssText = 'position:absolute;top:-9999px;width:100px;height:100px;overflow:scroll;';
	document.body.appendChild(probe);
	const width = probe.offsetWidth - probe.clientWidth;
	probe.remove();
	return width;
};

let holds = 0;

export const lockScroll = (): void => {
	holds += 1;
	if (holds > 1) {
		return;
	}

	// The scrollbar is about to disappear; reserve its width so the page does
	// not shift sideways underneath the dialog.
	const gutter = measureScrollbarWidth();
	if (gutter > 0) {
		document.body.style.setProperty(CSS_GUTTER_VAR, `${gutter}px`);
	}

	SELECTORS.forEach(selector => {
		const el = document.querySelector(selector);
		if (el) {
			el.classList.add(CSS_OPEN_CLASS);
		}
	});
};

export const unlockScroll = (): void => {
	if (holds === 0) {
		return;
	}

	holds -= 1;
	if (holds > 0) {
		return;
	}

	document.body.style.removeProperty(CSS_GUTTER_VAR);

	SELECTORS.forEach(selector => {
		const el = document.querySelector(selector);
		if (el) {
			el.classList.remove(CSS_OPEN_CLASS);
		}
	});
};

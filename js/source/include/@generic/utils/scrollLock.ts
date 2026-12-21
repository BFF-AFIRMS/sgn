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
		document.body.style.setProperty('--bff-dialog-gutter', `${gutter}px`);
	}
	document.body.classList.add('bff-dialog-open');
};

export const unlockScroll = (): void => {
	if (holds === 0) {
		return;
	}

	holds -= 1;
	if (holds > 0) {
		return;
	}

	document.body.classList.remove('bff-dialog-open');
	document.body.style.removeProperty('--bff-dialog-gutter');
};

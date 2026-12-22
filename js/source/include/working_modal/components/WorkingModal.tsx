import { Modal } from '../../@generic';

/**
 * The busy indicator shown while a request or job is in progress.
 *
 * It is a native `<dialog>` like the other React modals, so it is placed in the top layer
 * and stays visible above whichever dialog is already open.
 * 
 * It is not dismissible by the user.
 */
export const WorkingModal: React.FC<{ active: boolean }> = ({ active }) => (
	<Modal id="working_modal_react" show={active} label="Working" size="sm">
		<div className="tw:flex tw:flex-col tw:items-center tw:gap-3 tw:py-4" aria-busy={active}>
			<span className="glyphicon glyphicon-refresh tw:animate-spin tw:text-2xl" aria-hidden="true"></span>
			<span className="tw:text-gray-600">Working...</span>
		</div>
	</Modal>
);

=head1 DESCRIPTION

Coverage of filler accessions: expanding the layout with more cells than plots
leaves empty slots, applying a filler accession turns those slots into filler
plots, an accession that does not exist is rejected, and the created filler
plots survive a page reload.

The trial is created by this file, so the location and plot numbering the
filler plots derive from are known without depending on another file. Filler
plots are named C<< <trial id> filler <n> >>, which is what the assertions
below build from C<$trial_id>.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Filler_Trial', cassava_demo_layout('FM_FL_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {
	# =========================================================================
	# Filler Accession Validation & Creation
	# =========================================================================
	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$trial_id", 'Navigate to trial for filler accession tests');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG');

	# Reset invert flags and borders to establish standard orientation
	my $inv_rows = $t->driver->find_element('//label[contains(text(),"Invert Rows")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Uncheck Invert Rows') if $inv_rows->is_selected();
	my $inv_cols = $t->driver->find_element('//label[contains(text(),"Invert Columns")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Uncheck Invert Columns') if $inv_cols->is_selected();
	my $top_b = $t->driver->find_element('//label[contains(text(),"Top")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Uncheck Top border') if $top_b->is_selected();
	my $left_b = $t->driver->find_element('//label[contains(text(),"Left")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Left")]/input', 'xpath', 'Uncheck Left border') if $left_b->is_selected();
	my $bottom_b = $t->driver->find_element('//label[contains(text(),"Bottom")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Bottom")]/input', 'xpath', 'Uncheck Bottom border') if $bottom_b->is_selected();
	my $right_b = $t->driver->find_element('//label[contains(text(),"Right")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Right")]/input', 'xpath', 'Uncheck Right border') if $right_b->is_selected();
	$t->click_option_ok('//label[contains(text(),"Plot Layout:")]/following-sibling::select/option[@value="serpentine"]', 'xpath', 'Select Serpentine plot layout');

	# Expand to 6 columns x 4 rows. The empty slots fall in the last rows, so the
	# top-left cells stay empty until a filler accession is applied.
	set_dimensions(6, 4, undef, 0);
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(0, 0)"]/*[local-name()="rect"]', 'xpath')}), 'Empty space cell (0, 0) has no rect');

	# Test invalid filler accession error handling
	set_dimensions(6, 4, 'NONEXISTENT_FILLER_ACCESSION_XYZ', 0);
	my $invalid_filler_alert = $t->get_alert_text();
	like($invalid_filler_alert, qr/(?:not exist|not found|error)/i, 'Verify alert text when filler accession does not exist');
	$t->accept_alert_ok('Accept invalid filler accession alert');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(0, 0)"]/*[local-name()="rect"]', 'xpath')}), 'Empty space cell (0, 0) still has no rect after invalid filler accession');

	# Apply valid filler accession and verify filler plots rendered
	set_dimensions(6, 4, 'IITA-TMS-IBA980581', 0);
	find_plot_cell_ok(0, 0, $border_fill);
	find_plot_cell_ok(1, 0, $border_fill);
	find_plot_cell_ok(2, 0, $border_fill);

	# Verify details modal for unsaved filler plot
	click_plot_cell_ok(0, 0);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"Filler")]', 'xpath', 'Plot details modal opens for unsaved filler plot');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');

	# Colour by germplasm before submitting. The filler plots come back from
	# BrAPI with entryType 'test' (ObservationUnits.pm derives entryType from
	# is_a_control alone), so after a reload they are classified as data plots
	# and take their fill from the germplasm palette rather than the filler
	# grey. Without this the persisted plot_color_var would be parity.
	set_color_by('germplasm');

	# Submit layout changes to create filler plots in the database
	$t->click_ok('//button[contains(text(),"Submit Layout Changes")]', 'xpath', 'Click Submit Layout Changes button to create filler plots');
	my $confirm_filler_prompt = $t->get_alert_text();
	like($confirm_filler_prompt, qr/save this plot layout to the database/i, 'Verify confirmation prompt before submitting filler plots');
	$t->accept_alert_ok('Accept layout submission confirmation prompt');
	my $filler_success_alert = $t->get_alert_text();
	is($filler_success_alert, 'Field Plot layout submitted successfully!', 'Verify alert text for successful layout submission with filler plots');
	$t->accept_alert_ok('Accept layout submission success alert');
	$t->wait_for_network_idle();

	# Verify newly created filler plot details
	click_plot_cell_ok(0, 0);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"' . $trial_id . ' filler")]', 'xpath', 'Verify saved filler plot name in modal header');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(text(),"Accession")]]/td[2][contains(text(),"IITA-TMS-IBA980581")]', 'xpath', 'Verify filler accession name IITA-TMS-IBA980581 in details modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');

	# Verify persistence across page reload
	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$trial_id", 'Reload trial page to verify persistence of filler plots');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on reloaded page');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on reloaded page');
	find_plot_cell_ok(0, 0, $palette[4]);
	click_plot_cell_ok(0, 0);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"' . $trial_id . ' filler")]', 'xpath', 'Verify persisted filler plot name in modal header after reload');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(text(),"Accession")]]/td[2][contains(text(),"IITA-TMS-IBA980581")]', 'xpath', 'Verify persisted filler accession name in details modal after reload');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

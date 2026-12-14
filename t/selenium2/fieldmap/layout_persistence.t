=head1 DESCRIPTION

Coverage of saving a trial's layout display settings to the database and reading
them back after a reload: the colour, label and size options, the invert flags,
the four border selections, the north arrow angle, and the secondary axis labels
and values. It also covers the two toolbar actions that need a stored layout -
the section header's Download Spatial Layout button and Print Fieldmap.

The settings live in two different stores, which is why the persistence checks
below read them back through the UI rather than from a single place: the display
options are kept in each plot's additional-information blob, while the north
arrow and secondary axis are project properties.

The trial is created by this file, and the layout is deleted and rebuilt into a
known starting state before anything is submitted, so nothing here depends on
which other file ran first. The trial's own layout rows are new, so
clean_up_db removes what this file writes.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Persistence_Trial', cassava_demo_layout('FM_LP_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Delete Spatial Layout
	# =========================================================================
	$t->click_ok("delete_field_map_hm_link", "id", "Click Delete Spatial Layout");
	$t->accept_alert_ok("Confirm Delete Spatial Layout");
	$t->accept_alert_ok("Accept Field map deletion successful Dialog Box");

	# Reset fieldmap state
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Starting Grid State
	# =========================================================================
	# Everything below asserts on a 4 column by 7 row grid with the rows
	# inverted and top, left and right borders shown, and the north arrow
	# rotated once. Put the grid into that state rather than inheriting it from
	# another test file.
	set_dimensions(4, 7, undef, 0);
	set_north_arrow_angle(90);
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Check Invert Rows checkbox');
	for my $side ('Top', 'Left', 'Right') {
		$t->click_ok('//label[contains(text(),"' . $side . '")]/input', 'xpath', "Check $side border");
	}

	# =========================================================================
	# Column Inversion, Layout Rotation, & North Arrow Tracking
	# =========================================================================

	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Click Invert Columns checkbox');
	find_plot_label_ok('207', 1, 3);
	find_north_arrow_ok(270);
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	find_plot_label_ok('207', 5, 1);
	find_north_arrow_ok(0);

	# =========================================================================
	# Submit Layout Changes & Verify Persistence on Page Reload
	# =========================================================================
	# Test canceling the submission confirm prompt
	$t->click_ok('//button[contains(text(),"Submit Layout Changes")]', 'xpath', 'Click Submit Layout Changes button to test cancellation');
	my $confirm_prompt = $t->get_alert_text();
	like($confirm_prompt, qr/save this plot layout to the database/i, 'Verify layout submission confirmation prompt text');
	$t->driver->dismiss_alert();

	# Configure distinct layout settings and submit
	set_color_by('germplasm');
	set_label_by('germplasm');
	set_label_size(12);
	set_north_arrow_angle(60);
	set_secondary_axis('Saved Sec X', 'Saved Sec Y', 'sx1,sx2,sx3,sx4', 'sy1,sy2,sy3,sy4');

	# Ensure Invert Rows and Invert Columns are checked
	my $invert_rows_elem = $t->driver->find_element('//label[contains(text(),"Invert Rows")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Check Invert Rows') unless $invert_rows_elem->is_selected();
	my $invert_cols_elem = $t->driver->find_element('//label[contains(text(),"Invert Columns")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Check Invert Columns') unless $invert_cols_elem->is_selected();

	# Ensure Top and Left borders are checked, Bottom and Right unchecked
	my $top_border_elem = $t->driver->find_element('//label[contains(text(),"Top")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Check Top border') unless $top_border_elem->is_selected();
	my $left_border_elem = $t->driver->find_element('//label[contains(text(),"Left")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Left")]/input', 'xpath', 'Check Left border') unless $left_border_elem->is_selected();
	my $right_border_elem = $t->driver->find_element('//label[contains(text(),"Right")]/input', 'xpath');
	$t->click_ok('//label[contains(text(),"Right")]/input', 'xpath', 'Uncheck Right border') if $right_border_elem->is_selected();

	# Confirm and submit layout
	$t->click_ok('//button[contains(text(),"Submit Layout Changes")]', 'xpath', 'Click Submit Layout Changes button');
	$confirm_prompt = $t->get_alert_text();
	like($confirm_prompt, qr/save this plot layout to the database/i, 'Verify confirmation prompt before submitting');
	$t->accept_alert_ok('Accept layout submission confirmation prompt');
	my $success_alert = $t->get_alert_text();
	is($success_alert, 'Field Plot layout submitted successfully!', 'Verify alert text for successful layout submission');
	$t->accept_alert_ok('Accept layout submission success alert');
	$t->wait_for_network_idle();

	# Reload page and verify all submitted changes were persisted to database
	$t->get_ok("/breeders/trial/${trial_id}", "Reload trial $trial_id page to verify persistence");
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on reloaded page');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on reloaded page');

	is($t->driver->find_element('//label[contains(text(),"Color By:")]/following-sibling::select', 'xpath')->get_attribute('value'), 'germplasm', 'Persisted Color By is germplasm');
	is($t->driver->find_element('//label[contains(text(),"Label By:")]/following-sibling::select', 'xpath')->get_attribute('value'), 'germplasm', 'Persisted Label By is germplasm');
	is($t->driver->find_element('//label[contains(text(),"Label Size:")]/following-sibling::input', 'xpath')->get_attribute('value'), '12', 'Persisted Label Size is 12');
	is($t->driver->find_element('//label[contains(text(),"North Angle")]/following-sibling::input', 'xpath')->get_attribute('value'), '60', 'Persisted North Angle input is 60');
	ok($t->driver->find_element('//label[contains(text(),"Invert Rows")]/input', 'xpath')->is_selected(), 'Persisted Invert Rows is checked');
	ok($t->driver->find_element('//label[contains(text(),"Invert Columns")]/input', 'xpath')->is_selected(), 'Persisted Invert Columns is checked');
	ok($t->driver->find_element('//label[contains(text(),"Top")]/input', 'xpath')->is_selected(), 'Persisted Top border is checked');
	ok($t->driver->find_element('//label[contains(text(),"Left")]/input', 'xpath')->is_selected(), 'Persisted Left border is checked');
	find_north_arrow_ok(240);

	# Verify persisted secondary axis labels and active offset
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec X"]', 'xpath', 'Find persisted secondary x axis label Saved Sec X');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec Y"]', 'xpath', 'Find persisted secondary y axis label Saved Sec Y');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]/*[local-name()="g" and @transform="translate(80, 55)"]', 'xpath', 'Grid group transform offset is (80, 55) when secondary axis is active');

	# =========================================================================
	# Clear Secondary Axis & Verify Persistence
	# =========================================================================
	clear_secondary_axis();

	# Verify secondary axis elements removed from SVG
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec X"]', 'xpath')}), 'No secondary X label in SVG after clearing');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec Y"]', 'xpath')}), 'No secondary Y label in SVG after clearing');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="sx1"]', 'xpath')}), 'No secondary X value sx1 in SVG after clearing');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="sy1"]', 'xpath')}), 'No secondary Y value sy1 in SVG after clearing');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]/*[local-name()="g" and @transform="translate(50, 25)"]', 'xpath', 'Grid group transform offset reset to (50, 25) after clearing secondary axis');

	# Re-open Change Secondary Axis modal to verify inputs are empty
	$t->click_ok('//button[@title="Change Secondary Axis"]', 'xpath', 'Re-open Change Secondary Axis modal');
	is($t->driver->find_element('//label[contains(text(),"Secondary X Axis Label")]/following-sibling::input', 'xpath')->get_attribute('value'), '', 'Secondary X Axis Label input is empty');
	is($t->driver->find_element('//label[contains(text(),"Secondary Y Axis Label")]/following-sibling::input', 'xpath')->get_attribute('value'), '', 'Secondary Y Axis Label input is empty');
	is($t->driver->find_element('//label[contains(text(),"Secondary X Axis Values")]/following-sibling::input', 'xpath')->get_attribute('value'), '', 'Secondary X Axis Values input is empty');
	is($t->driver->find_element('//label[contains(text(),"Secondary Y Axis Values")]/following-sibling::input', 'xpath')->get_attribute('value'), '', 'Secondary Y Axis Values input is empty');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Cancel")]', 'xpath', 'Close Change Secondary Axis modal');

	# Submit layout changes to persist cleared secondary axis to database
	$t->click_ok('//button[contains(text(),"Submit Layout Changes")]', 'xpath', 'Click Submit Layout Changes to save cleared secondary axis');
	$t->accept_alert_ok('Accept layout submission confirmation prompt');
	my $clear_sec_alert = $t->get_alert_text();
	is($clear_sec_alert, 'Field Plot layout submitted successfully!', 'Verify alert text for successful layout submission with cleared secondary axis');
	$t->accept_alert_ok('Accept layout submission success alert');
	$t->wait_for_network_idle();

	# Reload page and verify secondary axis remains cleared in database and UI
	$t->get_ok("/breeders/trial/${trial_id}", "Reload trial $trial_id page to verify persistence of cleared secondary axis");
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on reloaded page');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on reloaded page');

	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec X"]', 'xpath')}), 'No secondary X label after reload');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="Saved Sec Y"]', 'xpath')}), 'No secondary Y label after reload');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]/*[local-name()="g" and @transform="translate(50, 25)"]', 'xpath', 'Grid group transform offset remains (50, 25) after reload');

	# Verify external header button (#trial_fieldmap_download_layout_button) opens Download CSV modal now that layout has coordinates
	$t->click_ok('trial_fieldmap_download_layout_button', 'id', 'Click external Download Spatial Layout button in section header');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Download Spatial Layout Customizer")]', 'xpath', 'Download Spatial Layout Customizer modal is open via external header button');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in Download CSV modal opened via external button');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Download Spatial Layout Customizer")]', 'xpath')}), 'Download CSV modal is closed after clicking Close');

	# =========================================================================
	# Print Field Map Action (Field Map View)
	# =========================================================================
	test_print_field_map_ok('Field Map View');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

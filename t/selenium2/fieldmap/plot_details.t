=head1 DESCRIPTION

Coverage of the plot details modal: viewing a plot's summary, replacing its
accession (including the curator override prompt), renaming the plot at the
same time, the accession autocomplete in both the details and dimensions
modals, and navigating to a plot's stock page by double-clicking it.

All of it works on one plot, so the trial is created by this file with the demo
layout and the grid is put into the state the assertions index against: 4
columns by 7 rows with the rows inverted and top, left and right borders shown.
That places plot 206 at cell (3, 3), which is the cell clicked throughout.

Replacing an accession and renaming a plot both write to the database, so this
file renames rather than sharing a plot with anything else. Everything it
creates belongs to a trial of its own, so clean_up_db removes it.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Selenium::Waiter qw(wait_until);

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Plot_Details_Trial', cassava_demo_layout('FM_PD_'));

# Replacing a plot accession only offers the curator override prompt when the
# trial already has assayed traits: CXGN::Trial::FieldMap::update_fieldmap_precheck
# refuses the edit once get_traits_assayed() is non-empty, and the controller
# turns that refusal into the warning the prompt is built from. Without a stored
# phenotype the edit simply succeeds and there is no prompt to accept.
my $override_trait = 'cass sink leaf|ADP|ug/g|week 16';
my %override_phenotypes;
$override_phenotypes{"FM_PD_$_"} = 100 + $_ for (103, 104, 206);
add_trial_phenotypes($f, $trial_id, $override_trait, \%override_phenotypes);

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Grid State for the Plot Details Checks
	# =========================================================================
	# The checks below index cells on a 4 column by 7 row grid with the rows
	# inverted and top, left and right borders shown, so put the grid into that
	# state rather than inheriting it from another test file.
	set_dimensions(4, 7, undef, 0);
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Check Invert Rows checkbox');
	for my $side ('Top', 'Left', 'Right') {
		$t->click_ok('//label[contains(text(),"' . $side . '")]/input', 'xpath', "Check $side border");
	}

	# =========================================================================
	# Plot Details Modal & Accession Replacement (Curator Override)
	# =========================================================================
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_PD_206")]', 'xpath', 'Verify initial plot name FM_PD_206 in modal header');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(text(),"Accession")]]/td[2][contains(text(),"IITA-TMS-IBA30572")]', 'xpath', 'Verify accession name IITA-TMS-IBA30572 is displayed in the details modal');
	$t->find_element_ok('//tr[td[contains(text(),"Plot Number")]]/td[2][contains(text(),"206")]', 'xpath', 'Verify plot number 206 is displayed in the details modal');
	$t->find_element_ok('//tr[td[contains(text(),"Coordinates")]]/td[2][contains(normalize-space(),"3 / 3")]', 'xpath', 'Verify coordinates are 3 / 3');
	$t->find_element_ok('//h5[contains(text(),"Plot Contents & Structure Hierarchy:")]/following-sibling::div/pre[contains(text(),"FM_PD_206")]', 'xpath', 'Verify plot contents and structure hierarchy is displayed in the details modal');

	# Replace accession and confirm curator override dialog
	$t->click_ok('//div[contains(@class,"show")]//a[contains(text(),"Replace")]', 'xpath', 'Click Replace Accession tab');
	$t->send_keys_ok('//div[contains(@class,"show")]//label[contains(normalize-space(),"Accession")]/following-sibling::div//input', 'xpath', 'XG120015', 'Set New Accession Name input to XG120015');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Update")]', 'xpath', 'Click Update Accession button');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Override")]', 'xpath', 'Click override button in modal');
	$t->accept_alert_ok('Accept alert after updating accession');

	# Verify updated accession in plot details
	$t->wait_for_network_idle();
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(text(),"Accession")]]/td[2][contains(text(),"XG120015")]', 'xpath', 'Verify accession name XG120015 is displayed in the details modal');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_PD_206")]', 'xpath', 'Verify plot name remains FM_PD_206 when new plot name is omitted');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in details modal');

	# =========================================================================
	# Custom Plot Renaming on Accession Change
	# =========================================================================
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_PD_206")]', 'xpath', 'Verify plot name before custom renaming');
	$t->click_ok('//div[contains(@class,"show")]//a[contains(text(),"Replace")]', 'xpath', 'Click Replace Accession tab for custom renaming');
	$t->send_keys_ok('//div[contains(@class,"show")]//label[contains(normalize-space(),"Accession")]/following-sibling::div//input', 'xpath', 'IITA-TMS-IBA30572', 'Set New Accession Name input to IITA-TMS-IBA30572', clear => 1);
	$t->send_keys_ok('//div[contains(@class,"show")]//label[contains(text(),"New Plot Name")]/following-sibling::input', 'xpath', 'FM_PD_206_renamed', 'Set New Plot Name input to FM_PD_206_renamed', clear => 1);
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Update")]', 'xpath', 'Click Update Accession button with custom plot name');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Override")]', 'xpath', 'Click override button in modal');
	$t->accept_alert_ok('Accept alert after updating accession and plot name');
	$t->wait_for_network_idle();

	# Verify updated plot name and accession in plot details
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_PD_206_renamed")]', 'xpath', 'Verify updated plot name FM_PD_206_renamed in modal header');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(text(),"Accession")]]/td[2][contains(text(),"IITA-TMS-IBA30572")]', 'xpath', 'Verify accession name IITA-TMS-IBA30572 in details modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in details modal');

	# =========================================================================
	# Accession Autocomplete Dropdown Interaction (Plot Details Modal)
	# =========================================================================
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open for autocomplete testing');
	$t->click_ok('//div[contains(@class,"show")]//a[contains(text(),"Replace")]', 'xpath', 'Click Replace Accession tab for autocomplete test');

	my $replace_acc_input_xpath = '//div[contains(@class,"show")]//label[contains(normalize-space(),"Accession")]/following-sibling::div//input';
	my $replace_acc_dropdown_xpath = '//div[contains(@class,"show")]//label[contains(normalize-space(),"Accession")]/following-sibling::div//ul[contains(@class,"dropdown-menu")]';

	# Verify dropdown is not displayed initially
	ok(!scalar(@{$t->driver->find_elements($replace_acc_dropdown_xpath, 'xpath')}), 'Autocomplete dropdown is not displayed when input is empty');

	# Type partial search term
	$t->send_keys_ok($replace_acc_input_xpath, 'xpath', 'IITA-TMS', 'Type IITA-TMS into New Accession input', clear => 1);

	# Verify autocomplete suggestions dropdown appears with matching accessions
	$t->find_element_ok($replace_acc_dropdown_xpath, 'xpath', 'Autocomplete suggestions dropdown appears');
	$t->find_element_ok($replace_acc_dropdown_xpath . '//li[contains(.,"IITA-TMS-IBA980581")]', 'xpath', 'Find IITA-TMS-IBA980581 in suggestions');
	$t->find_element_ok($replace_acc_dropdown_xpath . '//li[contains(.,"IITA-TMS-IBA980002")]', 'xpath', 'Find IITA-TMS-IBA980002 in suggestions');

	# Test onBlur dismissal: clicking outside the input (e.g. modal title) dismisses suggestions
	$t->click_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title")]', 'xpath', 'Click modal title to blur accession input');
	ok((wait_until {
		scalar(@{$t->driver->find_elements($replace_acc_dropdown_xpath, 'xpath')}) == 0;
	} timeout => 5, interval => 0.5), 'Autocomplete dropdown dismissed on input blur');

	# Re-type partial search term to bring back suggestions
	$t->send_keys_ok($replace_acc_input_xpath, 'xpath', 'IITA-TMS-IBA98', 'Type IITA-TMS-IBA98 into New Accession input', clear => 1);
	$t->find_element_ok($replace_acc_dropdown_xpath, 'xpath', 'Autocomplete suggestions dropdown reappears');
	$t->find_element_ok($replace_acc_dropdown_xpath . '//li[contains(.,"IITA-TMS-IBA980581")]', 'xpath', 'Find IITA-TMS-IBA980581 in suggestions again');

	# Click a suggestion from the dropdown and verify selection
	click_synthetic($replace_acc_dropdown_xpath . '//li[contains(.,"IITA-TMS-IBA980581")]');
	is($t->driver->find_element($replace_acc_input_xpath, 'xpath')->get_attribute('value'), 'IITA-TMS-IBA980581', 'Accession input populated with clicked suggestion');
	ok((wait_until {
		scalar(@{$t->driver->find_elements($replace_acc_dropdown_xpath, 'xpath')}) == 0;
	} timeout => 5, interval => 0.5), 'Autocomplete dropdown dismissed after selecting suggestion');

	# Clear the input and verify no dropdown is shown
	$t->clear_ok($replace_acc_input_xpath, 'xpath', 'Clear New Accession input');
	sleep(1);
	ok(!scalar(@{$t->driver->find_elements($replace_acc_dropdown_xpath, 'xpath')}), 'Autocomplete dropdown is not displayed when input is cleared');

	# Close Plot Details modal without submitting
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal after autocomplete test');

	# =========================================================================
	# Accession Autocomplete Dropdown Interaction (Dimensions Modal)
	# =========================================================================
	$t->click_ok('//button[@title="Change Dimensions"]', 'xpath', 'Click Change Dimensions button for autocomplete test');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(text(),"Change Layout Dimensions")]', 'xpath', 'Change Layout Dimensions modal is open');

	my $filler_acc_input_xpath = '//div[contains(@class,"show")]//label[contains(text(),"Filler Accession")]/following-sibling::div//input';
	my $filler_acc_dropdown_xpath = '//div[contains(@class,"show")]//label[contains(text(),"Filler Accession")]/following-sibling::div//ul[contains(@class,"dropdown-menu")]';

	# Verify dropdown is not displayed initially
	ok(!scalar(@{$t->driver->find_elements($filler_acc_dropdown_xpath, 'xpath')}), 'Filler accession autocomplete dropdown is not displayed initially');

	# Type non-existent query to verify no dropdown appears
	$t->send_keys_ok($filler_acc_input_xpath, 'xpath', 'NONEXISTENT_ACCESSION_XYZ', 'Type non-existent term into Filler Accession input', clear => 1);
	sleep(1);
	ok(!scalar(@{$t->driver->find_elements($filler_acc_dropdown_xpath, 'xpath')}), 'Filler accession autocomplete dropdown is not displayed for non-existent query');

	# Type partial search term
	$t->send_keys_ok($filler_acc_input_xpath, 'xpath', 'TMEB', 'Type TMEB into Filler Accession input', clear => 1);

	# Verify suggestions dropdown appears
	$t->find_element_ok($filler_acc_dropdown_xpath, 'xpath', 'Filler accession autocomplete suggestions dropdown appears');
	$t->find_element_ok($filler_acc_dropdown_xpath . '//li[contains(.,"TMEB693")]', 'xpath', 'Find TMEB693 in filler accession suggestions');

	# Click suggestion item and verify selection
	click_synthetic($filler_acc_dropdown_xpath . '//li[contains(.,"TMEB693")]');
	is($t->driver->find_element($filler_acc_input_xpath, 'xpath')->get_attribute('value'), 'TMEB693', 'Filler Accession input populated with clicked suggestion');
	ok((wait_until {
		scalar(@{$t->driver->find_elements($filler_acc_dropdown_xpath, 'xpath')}) == 0;
	} timeout => 5, interval => 0.5), 'Filler accession dropdown dismissed after selecting suggestion');

	# Clear the Filler Accession input before canceling so no state lingers
	$t->clear_ok($filler_acc_input_xpath, 'xpath', 'Clear Filler Accession input before canceling modal');

	# Cancel and close Change Dimensions modal
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Cancel")]', 'xpath', 'Cancel and close Change Dimensions modal');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Change Layout Dimensions")]', 'xpath')}), 'Change Layout Dimensions modal is closed');

	# =========================================================================
	# Double-Click Plot Navigation
	# =========================================================================
	my $plot_206 = $f->bcs_schema->resultset('Stock::Stock')->find({ uniquename => 'FM_PD_206_renamed' })
		|| $f->bcs_schema->resultset('Stock::Stock')->find({ uniquename => 'FM_PD_206' });
	my $plot_206_id = $plot_206 ? $plot_206->stock_id : undef;
	ok($plot_206_id, "Found stock ID for plot 206: $plot_206_id");

	# Hook window.open to track URLs passed from PlotLayer double click
	setup_window_open_handler();
	$t->driver->execute_script('window.__lastOpenedUrl = null;');

	my $orig_handle = $t->driver->get_current_window_handle();
	my @handles_before = @{$t->driver->get_window_handles()};

	double_click_plot_cell_ok(3, 3);

	# Wait past the 250ms single-click timer
	sleep(1);

	my $opened_url = $t->driver->execute_script('return window.__lastOpenedUrl;');
	is($opened_url, "/stock/$plot_206_id/view", "Verify window.open called with /stock/$plot_206_id/view on double click");
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Plot Details")]', 'xpath')}), 'Plot Details modal did not open on double click');

	# If a new window or tab was opened, verify its URL, close it, and switch back
	my $has_new_window = eval {
		wait_until {
			scalar(@{$t->driver->get_window_handles()}) > scalar(@handles_before);
		} timeout => 5;
	};

	if ($has_new_window) {
		my @handles_after = @{$t->driver->get_window_handles()};
		my ($new_handle) = grep { $_ ne $orig_handle } @handles_after;
		if ($new_handle) {
			$t->driver->switch_to_window($new_handle);
			eval {
				wait_until {
					my $url = $t->driver->get_current_url();
					return $url && $url =~ m{/stock/$plot_206_id/view};
				} timeout => 10;
			};
			like($t->driver->get_current_url(), qr{/stock/$plot_206_id/view}, "New window URL contains /stock/$plot_206_id/view");
			$t->driver->close();
			$t->driver->switch_to_window($orig_handle);
		}
	}

	# Verify normal single click still opens details modal afterwards
	click_plot_cell_ok(3, 3);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_PD_206")]', 'xpath', 'Plot details modal opens on single click after double-click test');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

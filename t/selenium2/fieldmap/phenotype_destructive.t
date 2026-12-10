=head1 DESCRIPTION

Coverage of the destructive phenotype actions: suppressing a plot's measurement,
re-suppressing the same plot to check the server rejects the duplicate, and
deleting the assayed trait from the trial.

The trial and its phenotype values are created by this file, so deleting the
trait here cannot disturb another file's data and nothing depends on the order
the field map tests run in. A separate trait from the one the heatmap coverage
asserts colours on is used for the same reason.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Destructive_Trial', cassava_demo_layout('FM_PD_'));

# The cvterm name is what the ontology stores; the layout dropdown shows
# BrAPI's name|db:accession form, so both are needed.
my $trait_name    = 'cass sink leaf|ADP|ug/g|week 16';
my $trait_display = 'cass sink leaf|ADP|ug/g|week 16|COMP:0000010';

# Only a plot carrying a value for the trait can have one suppressed, so the
# plots the assertions below touch are all given a value.
my %phenotype_values;
$phenotype_values{"FM_PD_$_"} = 100 + $_ for (103, 104, 105, 106, 107);

add_trial_phenotypes($f, $trial_id, $trait_name, \%phenotype_values);

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Phenotype Measurement Suppression Workflow
	# =========================================================================
	# Select the trait this file owns; deleting it below must not affect any
	# other field map file.
	set_layout_view($trait_display);

	# Open plot details modal and suppress phenotype value
	click_plot_cell_ok(0, 2);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open');
	$t->click_ok('//div[contains(@class,"show")]//a[contains(text(),"Replace")]', 'xpath', 'Click Replace tab in plot details modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Suppress Current Trait Value")]', 'xpath', 'Click Suppress Current Trait Value button');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Suppress Plot Phenotype Measurement")]', 'xpath', 'Suppress phenotype modal is open');
	$t->find_element_ok('//div[contains(@class,"show")]//div[strong[contains(text(),"Plot Name:")]]', 'xpath', 'Verify plot name in suppress modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(@class,"btn-danger") and contains(text(),"Suppress Phenotype")]', 'xpath', 'Click Suppress Phenotype button');
	my $alert_text = $t->get_alert_text();
	$t->accept_alert_ok('Accept alert after suppressing phenotype');
	is($alert_text, 'Phenotype was suppressed successfully!', 'Verify alert text for successful suppression');
	$t->wait_for_network_idle();

	# Attempt re-suppression on already-suppressed plot to verify the server has recorded our change
	# and prevents duplicate suppression
	click_plot_cell_ok(0, 2);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open');
	$t->click_ok('//div[contains(@class,"show")]//a[contains(text(),"Replace")]', 'xpath', 'Click Replace tab in plot details modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Suppress Current Trait Value")]', 'xpath', 'Click Suppress Current Trait Value button');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Suppress Plot Phenotype Measurement")]', 'xpath', 'Suppress phenotype modal is open');
	$t->find_element_ok('//div[contains(@class,"show")]//div[strong[contains(text(),"Plot Name:")]]', 'xpath', 'Verify plot name in suppress modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(@class,"btn-danger") and contains(text(),"Suppress Phenotype")]', 'xpath', 'Click Suppress Phenotype button');
	$alert_text = $t->get_alert_text();
	$t->accept_alert_ok('Accept alert after suppressing phenotype');
	is($alert_text, 'This plot phenotype has already been suppressed.', 'Verify alert text for already suppressed phenotype');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(@class,"btn-danger") and contains(text(),"Suppress Phenotype")]/preceding-sibling::button[contains(text(),"Close")]', 'xpath', 'Click Close button in suppress modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in plot details modal');

	# =========================================================================
	# Assayed Trait Deletion Workflow
	# =========================================================================
	# Open modal and test cancel/close
	$t->click_ok('//button[contains(text(),"Delete Selected Trait")]', 'xpath', 'Click Delete Selected Trait button to test cancel');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Assayed Trait Deletion")]', 'xpath', 'Assayed Trait Deletion modal is open');
	$t->find_element_ok('//div[contains(@class,"show")]//p[contains(text(),"Are you sure you want to delete this assayed trait?")]', 'xpath', 'Verify delete trait warning text');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in Delete Trait modal');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Assayed Trait Deletion")]', 'xpath')}), 'Delete Trait modal is closed');

	# Open modal and confirm deletion
	$t->click_ok('//button[contains(text(),"Delete Selected Trait")]', 'xpath', 'Click Delete Selected Trait button to confirm deletion');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Assayed Trait Deletion")]', 'xpath', 'Assayed Trait Deletion modal is open again');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(@class,"btn-danger") and contains(text(),"Delete Trait")]', 'xpath', 'Click Delete Trait confirm button in modal');
	$alert_text = $t->get_alert_text();
	$t->accept_alert_ok('Accept alert after deleting trait');
	is($alert_text, 'Trait deleted successfully!', 'Verify alert text for successful trait deletion');
	$t->wait_for_network_idle();

	# Verify trait is removed and layout view resets to fieldmap
	ok(!scalar(@{$t->driver->find_elements('//label[contains(text(),"Select Layout View:")]/following-sibling::select//option[contains(text(),"' . $trait_display . '")]', 'xpath')}), 'Deleted trait option is no longer in Select Layout View dropdown');
	ok(!scalar(@{$t->driver->find_elements('//div[@id="legend_list"]//span[contains(.,"Low trait value")]', 'xpath')}), 'Low trait value legend not present after trait deletion');
	ok(!scalar(@{$t->driver->find_elements('//div[@id="legend_list"]//div[contains(@style,"linear-gradient")]', 'xpath')}), 'Gradient bar not present after trait deletion');
	ok(!scalar(@{$t->driver->find_elements('//button[contains(text(),"Delete Selected Trait")]', 'xpath')}), 'Delete Selected Trait button not present after trait deletion');
	ok(!scalar(@{$t->driver->find_elements('//button[contains(text(),"Download Heatmap Image")]', 'xpath')}), 'Download Heatmap Image button not present after trait deletion');
	ok(!scalar(@{$t->driver->find_elements('//button[contains(text(),"View Controls")]', 'xpath')}), 'View Controls button not present in Field Layout view');
	find_plot_cell_ok(0, 2, $odd_block_fill);
	find_plot_cell_ok(0, 1, $even_block_fill);
	find_plot_cell_ok(4, 2, $check_fill);
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

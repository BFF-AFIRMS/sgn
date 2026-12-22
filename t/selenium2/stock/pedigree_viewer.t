=head1 DESCRIPTION

Coverage of pedigreeViewer UI in the Pedigree section of the stock page.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;
use File::Slurp;
use SGN::Test::Fixture;
use SGN::Test::WWW::WebDriver;

my $t = SGN::Test::WWW::WebDriver->new();
my $f = SGN::Test::Fixture->new();

# Same host directory, mounted under a different path in each container.
my $upload_dir = '/home/seluser/Downloads';

$t->while_logged_in_as("curator", sub {

    # =========================================================================
    # Create grafts
    # =========================================================================

    $t->get_ok('/breeders/accessions/', 'Navigate to /breeders/accessions');

    $t->click_ok('upload_grafts_link', 'id', 'Click Upload Grafts');
    my $upload_graft_path = "/selenium/downloads/upload_graft.tsv";
    my $upload_graft_tsv = (
        "graft accession\tscion accession\trootstock accession
        scion_and_rootstock\ttest_accession1\ttest_accession2
        scion_only\ttest_accession1\t
        " =~ s/^[\s]+//mgr
    );
    write_file($upload_graft_path, $upload_graft_tsv);
    my $selenium_file_path = "$upload_dir/upload_graft.tsv";

    $t->send_keys_ok('graft_uploaded_file', 'id', $selenium_file_path, 'Select Upload Graft File Path');
    $t->click_ok('upload_graft_dialog_submit', 'id', 'Click Validate');
    $t->click_ok('upload_graft_store', 'id', 'Click Store');
    $t->find_element_ok('//h2[contains(text(), "The graft upload was successful")]', 'xpath', 'Wait for The graft upload was successful');

    # =========================================================================
    # Pedigree Viewer App
    # =========================================================================

    # Here is a general overview of the relationships we are going to test
    # .
    # ├── test_accession1 (female parent / scion)
    # │   ├── test_accession4 (cross)
    # │   ├── scion_only (clone)
    # │   └── scion_and_rootstock (clone)
    # │
    # ├── test_accession2 (male parent / rootstock)
    # │   ├── test_accession4 (cross)
    # │   └── scion_and_rootstock (clone)
    # │
    # ├── test_accession4 (female parent)
    # │   ├── new_test_crossP001 (cross)
    # │   ├── ...
    # │   └── new_test_crossP010 (cross)
    # │
    # └── test_accession5 (male parent)
    #     ├── new_test_crossP001 (cross)
    # │   ├── ...
    # │   └── new_test_crossP010 (cross)

    $t->get_ok('/stock/38840/view', 'Navigate to test_accession1 stock page');
    $t->click_ok('stock_pedigree_section_onswitch', 'id', 'Open pedigree section');
    $t->wait_for_network_idle();
    my $app_xpath = '//*[local-name()="svg" and @class="pedigreeViewer"]';
    my $text_xpath = "$app_xpath//*[local-name()='text' and";
    my $path_xpath = "$app_xpath//*[local-name()='path' and";
    my $rect_xpath = "$app_xpath//*[local-name()='rect' and";
    $t->find_element_ok("$app_xpath", 'xpath', 'Find pedigreeViewer');

    # Check children of test_accession_1
    $t->find_element_ok("$text_xpath text()='test_accession1']", 'xpath', 'Find node test_accession1');
    $t->click_ok("$text_xpath \@id='child_expander_test_accession1']", 'xpath', 'Expand children of test_accession1');
    $t->find_element_ok("$path_xpath \@id='test_accession1->mid' and \@stroke='red']", 'xpath', 'Link from test_accession1 is red');
    $t->click_ok("$text_xpath \@id='group_expander_test_accession1']", 'xpath', 'Expand children group of test_accession1');

    # Check child nodes of test_accession1
    $t->find_element_ok("$text_xpath text()='test_accession4']", 'xpath', 'Find node test_accession4');
    $t->find_element_ok("$text_xpath text()='scion_and_rootstock']", 'xpath', 'Find node scion_and_rootstock');
    $t->find_element_ok("$text_xpath text()='scion_only']", 'xpath', 'Find node scion_only');

    # Check child links of test_accession1
    $t->find_element_ok("$path_xpath \@id='mid->test_accession4' and \@stroke='purple']", 'xpath', 'Link to test-accession4 is purple');
    $t->find_element_ok("$path_xpath \@id='mid->scion_and_rootstock' and \@stroke='purple']", 'xpath', 'Link to scion_and_rootstock is purple');
    $t->find_element_ok("$path_xpath \@id='mid->scion_only' and \@stroke='purple']", 'xpath', 'Link to scion_only is purple');

    # Child node colors of crosses vs clones
    $t->find_element_ok("$rect_xpath \@id='scion_and_rootstock_rect' and \@fill='black']", 'xpath', 'Clone has black fill');
    $t->find_element_ok("$rect_xpath \@id='test_accession4_rect' and \@fill='white']", 'xpath', 'Cross has white fill');

    # Check parents of test_accession4
    $t->click_ok("$text_xpath \@id='parent_expander_test_accession4']", 'xpath', 'Expand parents of test_accession4');
    $t->find_element_ok("$text_xpath text()='test_accession2']", 'xpath', 'Find node test_accession2');
    $t->find_element_ok("$path_xpath \@id='test_accession2->mid' and \@stroke='blue']", 'xpath', 'Link from test_accession2 is blue');

    # Check children of test_accession4
    $t->click_ok("$text_xpath \@id='child_expander_test_accession4']", 'xpath', 'Expand children of test_accession4');
    $t->find_element_ok("$path_xpath \@id='test_accession4->mid' and \@stroke='red']", 'xpath', 'Link from test_accession4 is red');
    $t->click_ok("$text_xpath \@id='group_expander_test_accession4']", 'xpath', 'Expand children group of test_accession4');

    # Check child nodes of test_accession4
    $t->find_element_ok("$text_xpath text()='new_test_crossP001']", 'xpath', 'Find node new_test_crossP001');
    $t->find_element_ok("$text_xpath text()='new_test_crossP010']", 'xpath', 'Find node new_test_crossP010');

    # Check parents of new_test_cross_P001
    $t->click_ok("$text_xpath \@id='parent_expander_new_test_crossP001']", 'xpath', 'Expand parents of new_test_crossP001');
    $t->find_element_ok("$text_xpath text()='test_accession5']", 'xpath', 'test_accession5');

    # Check marker data
    $t->find_element_ok("$text_xpath \@id='test_accession1_species_data_value' and text()='Solanum lycopersicum']", 'xpath', 'test_accession1 has species');
    $t->find_element_ok("$text_xpath \@id='test_accession1_synonym_data_value' and text()='test_accession1_synonym1']", 'xpath', 'test_accession1 has synonym1');
    $t->find_element_ok("$text_xpath \@id='test_accession2_synonym_data_value' and text()='test_accession2_synonym1']", 'xpath', 'test_accession2 has synonym1');
    $t->find_element_ok("$text_xpath \@id='test_accession2_synonym_data_value' and text()='test_accession2_synonym2']", 'xpath', 'test_accession2 has synonym2');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

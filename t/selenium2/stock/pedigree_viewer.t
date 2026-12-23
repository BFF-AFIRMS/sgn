=head1 DESCRIPTION

Coverage of pedigreeViewer UI in the Pedigree section of the stock page.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;
use File::Slurp;
use CXGN::Pedigree::AddFamilyNames;
use CXGN::Stock;
use SGN::Test::Fixture;
use SGN::Test::WWW::WebDriver;

my $t = SGN::Test::WWW::WebDriver->new();
my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;
my $dbh = $f->dbh;
my $phenome_schema = $f->phenome_schema();

# Same host directory, mounted under a different path in each container.
my $upload_dir = '/home/seluser/Downloads';

$t->while_logged_in_as("curator", sub {

    # General variable used throughout multiple tests
    my $app_xpath = '//*[local-name()="svg" and @class="pedigreeViewer"]';
    my $text_xpath = "$app_xpath//*[local-name()='text' and";
    my $path_xpath = "$app_xpath//*[local-name()='path' and";
    my $rect_xpath = "$app_xpath//*[local-name()='rect' and";

    # =========================================================================
    # Pedigree Viewer (General)
    # =========================================================================

    # .
    # ├── test_accession1 (female parent)
    # │   └── test_accession4 (cross)
    # │
    # ├── test_accession2 (male parent)
    # │   └── test_accession4 (cross)
    # │
    # ├── test_accession4 (female parent)
    # │   ├── new_test_crossP001 (cross)
    # │   ├── ...
    # │   └── new_test_crossP010 (cross)
    # │
    # └── test_accession5 (male parent)
    #     ├── new_test_crossP001 (cross)
    #     ├── ...
    #     └── new_test_crossP010 (cross)

    $t->get_ok('/stock/38840/view', 'Navigate to test_accession1 stock page');
    $t->click_ok('stock_pedigree_section_onswitch', 'id', 'Open pedigree section');
    $t->wait_for_network_idle();
    $t->find_element_ok("$app_xpath", 'xpath', 'Find pedigreeViewer');

    # Check children of test_accession_1
    $t->find_element_ok("$text_xpath text()='test_accession1']", 'xpath', 'Find node test_accession1');
    $t->click_ok("$text_xpath \@id='child_expander_test_accession1']", 'xpath', 'Expand children of test_accession1');
    $t->find_element_ok("$path_xpath \@id='test_accession1->mid' and \@stroke='red']", 'xpath', 'Link from test_accession1 is red');

    # Check child nodes of test_accession1
    $t->find_element_ok("$text_xpath text()='test_accession4']", 'xpath', 'Find node test_accession4');

    # Check child links of test_accession1
    $t->find_element_ok("$path_xpath \@id='mid->test_accession4' and \@stroke='purple']", 'xpath', 'Link to test-accession4 is purple');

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

    # =========================================================================
    # Pedigree Viewer (Cross vs. Graft)
    # =========================================================================

    # .
    # ├── test_accession1 (female parent / scion)
    # │   ├── test_accession4 (cross)
    # │   ├── scion_only (clone)
    # │   └── scion_and_rootstock (clone)
    # │
    # └── test_accession2 (male parent / rootstock)
    #     ├── test_accession4 (cross)
    #     └── scion_and_rootstock (clone)

    # Create grafts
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

    my $scion_and_rootstock_id = $schema->resultset('Stock::Stock')->find({uniquename => 'scion_and_rootstock'})->stock_id();
    my $scion_only_id = $schema->resultset('Stock::Stock')->find({uniquename => 'scion_only'})->stock_id();

    # Open pedigreeViewer
    $t->get_ok('/stock/38840/view', 'Navigate to test_accession1 stock page');
    $t->click_ok('stock_pedigree_section_onswitch', 'id', 'Open pedigree section');
    $t->wait_for_network_idle();
    $t->find_element_ok("$app_xpath", 'xpath', 'Find pedigreeViewer');

    $t->click_ok("$text_xpath \@id='child_expander_test_accession1']", 'xpath', 'Expand children of test_accession1');
    $t->click_ok("$text_xpath \@id='group_expander_test_accession1']", 'xpath', 'Expand children group of test_accession1');

    # Nodes
    $t->find_element_ok("$text_xpath text()='scion_and_rootstock']", 'xpath', 'Find node scion_and_rootstock');
    $t->find_element_ok("$text_xpath text()='scion_only']", 'xpath', 'Find node scion_only');

    # Link colors
    $t->find_element_ok("$path_xpath \@id='mid->scion_and_rootstock' and \@stroke='purple']", 'xpath', 'Link to scion_and_rootstock is purple');
    $t->find_element_ok("$path_xpath \@id='mid->scion_only' and \@stroke='purple']", 'xpath', 'Link to scion_only is purple');

    # Child node colors of crosses vs clones
    $t->find_element_ok("$rect_xpath \@id='scion_and_rootstock_rect' and \@fill='black']", 'xpath', 'Clone has black fill');
    $t->find_element_ok("$rect_xpath \@id='test_accession4_rect' and \@fill='white']", 'xpath', 'Cross has white fill');

    # Delete grafts to reset database state
    CXGN::Stock->new({ schema => $schema, stock_id => $scion_and_rootstock_id })->hard_delete();
    CXGN::Stock->new({ schema => $schema, stock_id => $scion_only_id })->hard_delete();

    # =========================================================================
    # Marker Data (synonyms, familyName, crossType)
    # =========================================================================

    # Create family to check familyName and crossType
    my $family_name_add = CXGN::Pedigree::AddFamilyNames->new({
        chado_schema   => $schema,
        phenome_schema => $phenome_schema,
        dbh            => $dbh,
        cross_name     => 'new_test_cross',
        family_name    => 'test_family1',
        owner_name     => 'janedoe',
        family_type    => 'same_parents',
    });
    my $family_result = $family_name_add->add_family_name();
    ok(!defined $family_result->{error}, "Create family test_family1");

    # Open pedigreeViewer
    $t->get_ok('/stock/38840/view', 'Navigate to test_accession1 stock page');
    $t->click_ok('stock_pedigree_section_onswitch', 'id', 'Open pedigree section');
    $t->wait_for_network_idle();
    $t->find_element_ok("$app_xpath", 'xpath', 'Find pedigreeViewer');

    $t->click_ok("$text_xpath \@id='child_expander_test_accession1']", 'xpath', 'Expand children of test_accession1');
    $t->click_ok("$text_xpath \@id='parent_expander_test_accession4']", 'xpath', 'Expand parents of test_accession4');
    $t->click_ok("$text_xpath \@id='child_expander_test_accession4']", 'xpath', 'Expand children of test_accession4');
    $t->click_ok("$text_xpath \@id='group_expander_test_accession4']", 'xpath', 'Expand children group of test_accession4');
    $t->click_ok("$text_xpath \@id='parent_expander_new_test_crossP001']", 'xpath', 'Expand parents of new_test_crossP001');

    # Check marker data: synonyms
    $t->find_element_ok("$text_xpath \@id='test_accession1_synonym_data_value' and text()='test_accession1_synonym1']", 'xpath', 'test_accession1 has synonym1');
    $t->find_element_ok("$text_xpath \@id='test_accession2_synonym_data_value' and text()='test_accession2_synonym1']", 'xpath', 'test_accession2 has synonym1');
    $t->find_element_ok("$text_xpath \@id='test_accession2_synonym_data_value' and text()='test_accession2_synonym2']", 'xpath', 'test_accession2 has synonym2');

    # Check marker data: crossType
    $t->find_element_ok("$text_xpath \@id='test_accession4_crossType_data_value' and text()='biparental']", 'xpath', 'test_accession4 has crossType biparental');
    $t->find_element_ok("$text_xpath \@id='test_accession5_crossType_data_value' and text()='open']", 'xpath', 'test_accession5 has crossType open');

    # Check marker data: familyName and crossName
    $t->find_element_ok("$text_xpath \@id='new_test_crossP001_familyName_data_value' and text()='test_family1']", 'xpath', 'new_test_crossP001 has familyName test_family1');
    $t->find_element_ok("$text_xpath \@id='new_test_crossP002_familyName_data_value' and text()='test_family1']", 'xpath', 'new_test_crossP002 has familyName test_family1');
    $t->find_element_ok("$text_xpath \@id='new_test_crossP001_crossName_data_value' and text()='new_test_cross']", 'xpath', 'new_test_crossP001 has crossName new_test_cross');
    $t->find_element_ok("$text_xpath \@id='new_test_crossP002_crossName_data_value' and text()='new_test_cross']", 'xpath', 'new_test_crossP002 has crossName new_test_cross');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();

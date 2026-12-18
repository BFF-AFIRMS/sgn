=head1 DESCRIPTION

Coverage of the frontend UI for uploading grafts as stocks to the database,
including routes: /grafts/upload_verify, /grafts/upload_store

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;
use SGN::Test::WWW::WebDriver;
use SGN::Test::Fixture;
use File::Slurp;

my $t = SGN::Test::WWW::WebDriver->new();
my $f = SGN::Test::Fixture->new();

# Same host directory, mounted under a different path in each container.
my $upload_dir = '/home/seluser/Downloads';

$t->while_logged_in_as("curator", sub {

    # =========================================================================
    # Upload grafts with no issues
    # =========================================================================

    $t->get_ok('/breeders/accessions/', 'Navigate to /breeders/accessions');

    $t->click_ok('upload_grafts_link', 'id', 'Click Upload Grafts');
    my $upload_graft_path = "/selenium/downloads/upload_graft.tsv";
    my $upload_graft_tsv = (
        "graft accession\tscion accession\trootstock accession
        test_graft1\ttest_accession1\ttest_accession2
        test_graft2\ttest_accession3\ttest_accession4
        " =~ s/^[\s]+//mgr
    );
    write_file($upload_graft_path, $upload_graft_tsv);
    my $selenium_file_path = "$upload_dir/upload_graft.tsv";

    $t->send_keys_ok('graft_uploaded_file', 'id', $selenium_file_path, 'Select Upload Graft File Path');
    $t->click_ok('upload_graft_dialog_submit', 'id', 'Click Validate');
    $t->click_ok('upload_graft_store', 'id', 'Click Store');
    $t->find_element_ok('//h2[contains(text(), "The graft upload was successful")]', 'xpath', 'Wait for The graft upload was successful');

    # Check expected values for a successful upload
    my $list_of_uploaded_grafts = $t->get_attribute_ok('list_of_uploaded_grafts', 'id', 'innerHTML', 'Find the list_of_uploaded_grafts');
    like($list_of_uploaded_grafts, qr/test_graft1/, 'list_of_uploaded_grafts contains test_graft1');
    like($list_of_uploaded_grafts, qr/test_graft2/, 'list_of_uploaded_grafts contains test_graft2');

    # =========================================================================
    # Upload grafts with validation errors
    # =========================================================================

    $t->get_ok('/breeders/accessions/', 'Navigate to /breeders/accessions');

    # Upload graft file that contains errors
    $t->click_ok('upload_grafts_link', 'id', 'Click Upload Grafts');
    my $upload_graft_path = "/selenium/downloads/upload_graft.tsv";
    my $upload_graft_tsv = (
        "graft accession\tscion accession\trootstock accession
        \ttest_accession1\ttest_accession2
        empty_scion\t\ttest_accession2
        " =~ s/^[ ]+//mgr
    );
    write_file($upload_graft_path, $upload_graft_tsv);
    my $selenium_file_path = "$upload_dir/upload_graft.tsv";
    $t->send_keys_ok('graft_uploaded_file', 'id', $selenium_file_path, 'Select Upload Graft File Path');
    $t->click_ok('upload_graft_dialog_submit', 'id', 'Click Validate');
    $t->find_element_ok('//h3[contains(text(), "The Following Issues Were Identified")]', 'xpath', 'Issues are raised');

    # Check expected values for validation errors
    my $validation_errors = $t->get_attribute_ok('upload_graft_validation_errors', 'id', 'innerHTML', 'Locate validation errors');
    like($validation_errors, qr/Unknown graft accession: Uniquename cannot be an empty string/, 'Validation error caught empty graft accession');
    like($validation_errors, qr/empty_scion: Scion cannot be an empty string/, 'Validation error caught empty scion accession');
    like($validation_errors, qr/empty_scion: Parental scion does not exist in the database/, 'Validation error caught missing scion accession in database');

});

$t->driver->quit();
$f->clean_up_db();
done_testing();

use strict;
use warnings;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use CXGN::Trial::ParseUpload;
use Data::Dumper;

=head1 NAME

TrialUploadZeroBlockRep.t - layout upload parsers keep a block/rep number of 0

=head1 DESCRIPTION

A block or rep number of 0 is a real number, not a missing value. Perl treats
the string '0' as false, so the layout upload parsers used to drop it while
building the design hash, and the design store then fell back to the
unreplicated default of 1 (see
L<CXGN::Trial::TrialDesignStore::AbstractTrial/store>).

This test parses layout files whose plots carry a block/rep number of 0 and
checks that the parsed design keeps the 0, in all three upload formats. It
also checks that a plot with no rep number at all still omits it, so that the
default of 1 keeps applying to genuinely unreplicated plots.

The fixtures are F<t/data/trial/trial_layout_zero_block_rep.csv> (and its
I<xls> / I<xlsx> counterparts) and
F<t/data/trial/multiple_trial_design_zero_block_rep.csv>.

=cut

my $f = SGN::Test::Fixture->new();

# Design hashes are keyed by the row number within the upload file, so index
# them by plot name instead, which is what the assertions are about.
my $plots_by_name = sub {
    my $design = shift || {};
    my %by_name;
    foreach my $plot (values %$design) {
        next unless ref($plot) eq 'HASH' && $plot->{'plot_name'};
        $by_name{ $plot->{'plot_name'} } = $plot;
    }
    return \%by_name;
};

for my $extension ("csv", "xls", "xlsx") {

    my $parser = CXGN::Trial::ParseUpload->new({
        chado_schema => $f->bcs_schema,
        filename => "t/data/trial/trial_layout_zero_block_rep.$extension"
    });
    $parser->load_plugin('TrialGeneric');
    my $parsed_data = $parser->parse();

    ok($parsed_data, "TrialGeneric parses the $extension layout file");
    ok(!$parser->has_parse_errors, "TrialGeneric reports no errors for the $extension layout file")
        or diag(Dumper($parser->get_parse_errors));

    my $design = $plots_by_name->($parsed_data ? $parsed_data->{'design'} : undef);

    is($design->{'zero_block_rep_plot1'}->{'block_number'}, 0, "TrialGeneric $extension: block number 0 is kept");
    is($design->{'zero_block_rep_plot1'}->{'rep_number'}, 0, "TrialGeneric $extension: rep number 0 is kept");
    is($design->{'zero_block_rep_plot2'}->{'block_number'}, 0, "TrialGeneric $extension: block number 0 next to rep 1 is kept");
    is($design->{'zero_block_rep_plot3'}->{'block_number'}, 99, "TrialGeneric $extension: block number 99 is kept");
    is($design->{'zero_block_rep_plot3'}->{'rep_number'}, 0, "TrialGeneric $extension: rep number 0 next to block 99 is kept");
    ok(!exists $design->{'zero_block_rep_plot4'}->{'rep_number'}, "TrialGeneric $extension: a plot with no rep number still has none");
}

# MultipleTrialDesignGeneric is the plugin used for multi trial uploads
# (see bin/upload_multiple_trial_design.pl).
{
    my $parser = CXGN::Trial::ParseUpload->new({
        chado_schema => $f->bcs_schema,
        filename => "t/data/trial/multiple_trial_design_zero_block_rep.csv"
    });
    $parser->load_plugin('MultipleTrialDesignGeneric');
    my $parsed_data = $parser->parse();

    ok($parsed_data, 'MultipleTrialDesignGeneric parses the layout file');
    ok(!$parser->has_parse_errors, 'MultipleTrialDesignGeneric reports no errors for the layout file')
        or diag(Dumper($parser->get_parse_errors));

    my $trial = $parsed_data ? $parsed_data->{'test_zero_block_rep_trial'} : undef;
    ok($trial, 'MultipleTrialDesignGeneric parses the trial in the layout file');

    my $design = $plots_by_name->($trial ? $trial->{'design_details'} : undef);

    is($design->{'test_zero_block_rep_trial1'}->{'block_number'}, 0, 'MultipleTrialDesignGeneric: block number 0 is kept');
    is($design->{'test_zero_block_rep_trial1'}->{'rep_number'}, 0, 'MultipleTrialDesignGeneric: rep number 0 is kept');
    is($design->{'test_zero_block_rep_trial2'}->{'rep_number'}, 1, 'MultipleTrialDesignGeneric: rep number 1 next to block 0 is kept');
    is($design->{'test_zero_block_rep_trial3'}->{'block_number'}, 99, 'MultipleTrialDesignGeneric: block number 99 is kept');
    is($design->{'test_zero_block_rep_trial3'}->{'rep_number'}, 0, 'MultipleTrialDesignGeneric: rep number 0 next to block 99 is kept');
}

$f->clean_up_db();

done_testing();

use strict;
use warnings;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use SGN::Model::Cvterm;
use CXGN::Trial::TrialCreate;
use CXGN::Trial::TrialLayoutSearch;

=head1 NAME

TrialZeroBlockRep.t - a block/rep number of 0 survives trial storage

=head1 DESCRIPTION

A block or rep number of 0 is a real number, not a missing value. Perl
treats the string '0' as false, so the trial design store used to replace
it with the unreplicated default of 1 (see
L<CXGN::Trial::TrialDesignStore::AbstractTrial/store>).

This test stores a trial whose design carries plots with a block/rep
number of 0 and checks that the plot stockprops and the layout search
(which feeds the BrAPI observation units response and the fieldmap) report
0, while plots that genuinely have no block/rep are still defaulted to 1.

=cut

my $f = SGN::Test::Fixture->new();
$f->get_db_stats();

my $schema = $f->bcs_schema;
my $dbh = $f->dbh;

my @plot_names = (
    'test_trial_zero_block_rep_plot1',
    'test_trial_zero_block_rep_plot2',
    'test_trial_zero_block_rep_plot3',
);

my $organism = $schema->resultset('Organism::Organism')->find_or_create({
    genus => 'Test_genus',
    species => 'Test_genus test_species',
});

my $accession_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'accession', 'stock_type')->cvterm_id();

my @stock_names;
for (my $i = 1; $i <= 3; $i++) {
    my $stock_name = "test_stock_zero_block_rep$i";
    push @stock_names, $stock_name;
    $schema->resultset('Stock::Stock')->create({
        organism_id => $organism->organism_id,
        name => $stock_name,
        uniquename => $stock_name,
        type_id => $accession_cvterm_id,
    });
}

my $trial_location = 'test_location_for_zero_block_rep';
$schema->resultset('NaturalDiversity::NdGeolocation')->create({ description => $trial_location });

my $trial_type_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'Advanced Yield Trial', 'project_type')->cvterm_id();

my $design = {
    $plot_names[0] => {
        plot_name => $plot_names[0],
        plot_number => 1,
        stock_name => $stock_names[0],
        rep_number => 0,
        block_number => 0,
        row_number => 1,
        col_number => 1,
        is_a_control => 0,
    },
    $plot_names[1] => {
        plot_name => $plot_names[1],
        plot_number => 2,
        stock_name => $stock_names[1],
        rep_number => 0,
        block_number => 99,
        row_number => 1,
        col_number => 2,
        is_a_control => 0,
    },
    $plot_names[2] => {
        plot_name => $plot_names[2],
        plot_number => 3,
        stock_name => $stock_names[2],
        # no block_number / rep_number: this plot must still default to 1
        row_number => 1,
        col_number => 3,
        is_a_control => 0,
    },
};

my $trial_name = 'test_trial_zero_block_rep';

my $trial_create = CXGN::Trial::TrialCreate->new({
    chado_schema => $schema,
    dbh => $dbh,
    owner_id => 41,
    design => $design,
    program => 'test',
    trial_year => '2025',
    trial_description => 'trial with zero block and rep numbers',
    trial_location => $trial_location,
    trial_name => $trial_name,
    trial_type => $trial_type_id,
    design_type => 'RCBD',
    operator => 'janedoe',
});

my $save = $trial_create->save_trial();
ok($save->{trial_id}, 'stored the trial');
my $trial_id = $save->{trial_id};

my $rep_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'replicate', 'stock_property')->cvterm_id();
my $block_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'block', 'stock_property')->cvterm_id();

my $plot_stock_id = sub {
    my $plot_name = shift;
    my $stock = $schema->resultset('Stock::Stock')->find({ uniquename => $plot_name });
    return $stock ? $stock->stock_id : undef;
};

my $stockprop_value = sub {
    my ($stock_id, $cvterm_id) = @_;
    my $stockprop = $schema->resultset('Stock::Stockprop')->search({
        stock_id => $stock_id,
        type_id => $cvterm_id,
    })->first;
    return $stockprop ? $stockprop->value : undef;
};

my $plot1_id = $plot_stock_id->($plot_names[0]);
ok($plot1_id, 'plot 1 stock exists');
is($stockprop_value->($plot1_id, $rep_cvterm_id), 0, 'replicate stockprop of 0 is stored as 0');
is($stockprop_value->($plot1_id, $block_cvterm_id), 0, 'block stockprop of 0 is stored as 0');

my $plot2_id = $plot_stock_id->($plot_names[1]);
ok($plot2_id, 'plot 2 stock exists');
is($stockprop_value->($plot2_id, $rep_cvterm_id), 0, 'replicate stockprop of 0 next to block 99 is stored as 0');
is($stockprop_value->($plot2_id, $block_cvterm_id), 99, 'block stockprop 99 is untouched');

my $plot3_id = $plot_stock_id->($plot_names[2]);
ok($plot3_id, 'plot 3 stock exists');
is($stockprop_value->($plot3_id, $rep_cvterm_id), 1, 'missing rep number still defaults to 1');
is($stockprop_value->($plot3_id, $block_cvterm_id), 1, 'missing block number still defaults to 1');

# The layout search is what the BrAPI observation units response and the
# fieldmap are built from, so a 0 has to survive this layer as well.
my $layout_search = CXGN::Trial::TrialLayoutSearch->new({
    bcs_schema => $schema,
    data_level => 'plot',
    trial_list => [ $trial_id ],
});
my ($plots) = $layout_search->search();

my %plots_by_name = map { $_->{obsunit_uniquename} => $_ } @$plots;

my $plot1_row = $plots_by_name{$plot_names[0]};
ok($plot1_row, 'layout search returns plot 1');
is($plot1_row ? $plot1_row->{rep} : undef, 0, 'layout search reports rep 0');
is($plot1_row ? $plot1_row->{block} : undef, 0, 'layout search reports block 0');

my $plot2_row = $plots_by_name{$plot_names[1]};
ok($plot2_row, 'layout search returns plot 2');
is($plot2_row ? $plot2_row->{rep} : undef, 0, 'layout search reports rep 0 next to block 99');
is($plot2_row ? $plot2_row->{block} : undef, 99, 'layout search reports block 99');

my $plot3_row = $plots_by_name{$plot_names[2]};
ok($plot3_row, 'layout search returns plot 3');
is($plot3_row ? $plot3_row->{rep} : undef, 1, 'layout search reports the defaulted rep of 1');
is($plot3_row ? $plot3_row->{block} : undef, 1, 'layout search reports the defaulted block of 1');

$f->clean_up_db();

done_testing();

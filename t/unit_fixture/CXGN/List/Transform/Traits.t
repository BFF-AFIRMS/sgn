
use strict;
use warnings;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use CXGN::List::Transform;
use CXGN::Onto;
use CXGN::Trait;
use CXGN::Trait::Treatment;

my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema();
my $dbh = $f->dbh();

# -----------------------------------------------------------------------------
# Simple Tests

my $t = CXGN::List::Transform->new();

# Trait ids that don't exist in database
my $missing_traits = $t->transform($schema, 'trait_ids_2_order', [999998, 999999]);

is_deeply(\@{$missing_traits->{missing}}, [999998, 999999], 'Non-existent trait ids have expected missing');
is_deeply(\@{$missing_traits->{transform}}, [], 'Non-existent trait ids have expected transform');
is_deeply(\%{$missing_traits->{mapping}}, {}, 'Non-existent trait ids have expected mapping');

# No trait ids provided
my $empty_traits = $t->transform($schema, 'trait_ids_2_order', []);
is_deeply(\@{$empty_traits->{missing}}, [], 'Empty trait ids have expected missing');
is_deeply(\@{$empty_traits->{transform}}, [], 'Empty trait ids have expected transform');
is_deeply(\%{$empty_traits->{mapping}}, {}, 'Empty trait ids have expected mapping');

# Component ids that don't exist in database
my $missing_components = $t->transform($schema, 'trait_component_ids_2_order', [999998, 999999]);
is_deeply(\@{$missing_components->{missing}}, [999998, 999999], 'Non-existent component ids have expected missing');
is_deeply(\@{$missing_components->{transform}}, [], 'Non-existent component ids have expected transform');
is_deeply(\%{$missing_components->{mapping}}, {}, 'Non-existent component ids have expected mapping');

# No component ids provided
my $empty_components = $t->transform($schema, 'trait_component_ids_2_order', []);
is_deeply(\@{$empty_components->{missing}}, [], 'Empty component ids have expected missing');
is_deeply(\@{$empty_components->{transform}}, [], 'Empty component ids have expected transform');
is_deeply(\%{$empty_components->{mapping}}, {}, 'Empty component ids have expected mapping');

# -----------------------------------------------------------------------------
# Create composed traits and treatments with time ontology

my $weight_id = $schema->resultset('Cv::Cvterm')->find({name => 'weight of mashed cassava cake in kg'})->cvterm_id();
my $root_color_id = $schema->resultset('Cv::Cvterm')->find({name => 'root color'})->cvterm_id();
my $cm_id = $schema->resultset('Cv::Cvterm')->find({name => 'cm'})->cvterm_id();
my $year_5_id = $schema->resultset('Cv::Cvterm')->find({name => 'year 5'})->cvterm_id();
my $year_10_id = $schema->resultset('Cv::Cvterm')->find({name => 'year 10'})->cvterm_id();
my $month_2_id = $schema->resultset('Cv::Cvterm')->find({name => 'month 2'})->cvterm_id();
my $week_5_id = $schema->resultset('Cv::Cvterm')->find({name => 'week 5'})->cvterm_id();

my $new_trait_names = {
    'root color|year 10' => "$root_color_id,$year_10_id,$cm_id",    
    'root color|year 10|week 5' => "$root_color_id,$year_10_id,$week_5_id,$cm_id",
    'root color|year 10|month 2' => "$root_color_id,$year_10_id,$month_2_id,$cm_id",
    'root color|year 5' => "$root_color_id,$year_5_id,$cm_id",
    'weight of mashed cassava cake in kg|year 10' => "$weight_id,$year_10_id",
    'weight of mashed cassava cake in kg|year 5' => "$weight_id,$year_5_id",
};

# Create composed traits
my $onto = CXGN::Onto->new( { schema => $schema } );
$onto->store_composed_term($new_trait_names, 'trait');
my @trait_ids = map { $schema->resultset('Cv::Cvterm')->find({name => $_})->cvterm_id(); } keys %$new_trait_names;
my @new_traits = map { CXGN::Trait->new({bcs_schema=>$schema, cvterm_id=>$_}) } @trait_ids;

# Create treatment
my $treatment = CXGN::Trait::Treatment->new({
    bcs_schema => $schema,
    definition => 'A treatment to test trait sorting',
    name => 'watered',
    format => 'boolean'
});

my $exp_treatment_root_term = '["Experimental treatment ontology|EXPERIMENT_TREATMENT:0000000"]';
$treatment->store($exp_treatment_root_term);
my $treatment_id = $schema->resultset('Cv::Cvterm')->find({name => $treatment->name()})->cvterm_id();

# Create synonym
my $treatment_cvterm = $schema->resultset('Cv::Cvterm')->find({cvterm_id => $treatment_id});
$treatment_cvterm->add_synonym('Wt');

# Create composed treatments
my $new_treatment_names = {
    'watered|week 5' => "$treatment_id,$week_5_id",
    'watered|month 2' => "$treatment_id,$month_2_id",
};
$onto->store_composed_term($new_treatment_names, 'experiment_treatment');

# -----------------------------------------------------------------------------
# Expected values

my @root_color_traits = ('root color|year 5', 'root color|year 10', 'root color|year 10|week 5', 'root color|year 10|month 2');
my @watered_treatments = ('watered', 'watered|week 5', 'watered|month 2');
my @weight_traits = ('weight of mashed cassava cake in kg|year 5', 'weight of mashed cassava cake in kg|year 10');

# root color synonym: "rtcol" EXACT []
# watered synonym: Wt
# weight of mashed cassava cake in kg synonym:  CakeWt_Meas_kg" EXACT []

my @expected_name_order = (@root_color_traits, @watered_treatments, @weight_traits);
my @expected_name_treatment_first_order = (@watered_treatments, @root_color_traits, @weight_traits);
my @expected_synonym_order = (@weight_traits, @root_color_traits, @watered_treatments);
my @expected_synonym_treatment_first_order = (@watered_treatments, @weight_traits, @root_color_traits);

my @trait_ids = ();
my $traits_rs = $schema->resultset('Cv::Cvterm')->search({name => {-in => \@expected_name_order}});
my @trait_display_names;
while (my $record = $traits_rs->next){
    push(@trait_ids, $record->cvterm_id());
    my $trait = CXGN::Trait->new({bcs_schema=>$schema, cvterm_id=>$record->cvterm_id()});
    push(@trait_display_names, $trait->display_name());
}

# Order Trait IDs by Name
my $trait_ids_2_order_name = $t->transform($schema, 'trait_ids_2_order', \@trait_ids, {method => 'name', treatment_first => 0});
my @observed_name_order = map { $trait_ids_2_order_name->{mapping}->{$_}->{name} } @{$trait_ids_2_order_name->{transform}};
is_deeply(\@observed_name_order, \@expected_name_order, 'Order Trait IDs by Name');

# Order Trait IDs by Name, Treatment first
my $trait_ids_2_order_name = $t->transform($schema, 'trait_ids_2_order', \@trait_ids, {method => 'name', treatment_first => 1});
my @observed_name_order = map { $trait_ids_2_order_name->{mapping}->{$_}->{name} } @{$trait_ids_2_order_name->{transform}};
is_deeply(\@observed_name_order, \@expected_name_treatment_first_order, 'Order Trait IDs by Name with Treatment First');

# Order Trait IDs by Synonym
my $trait_ids_2_order_synonym = $t->transform($schema, 'trait_ids_2_order', \@trait_ids,  {method => 'synonym', treatment_first => 0});
my @observed_synonym_order = map { $trait_ids_2_order_synonym->{mapping}->{$_}->{name} } @{$trait_ids_2_order_synonym->{transform}};
is_deeply(\@observed_synonym_order, \@expected_synonym_order, 'Order IDs by Synonym');

# Order Trait IDs by Synonym, Treatments First
my $trait_ids_2_order_synonym = $t->transform($schema, 'trait_ids_2_order', \@trait_ids,  {method => 'synonym', treatment_first => 1});
my @observed_synonym_order = map { $trait_ids_2_order_synonym->{mapping}->{$_}->{name} } @{$trait_ids_2_order_synonym->{transform}};
is_deeply(\@observed_synonym_order, \@expected_synonym_treatment_first_order, 'Order IDs by Synonym with Treatment First');

# Order Trait Names by Name
my $traits_2_order_name = $t->transform($schema, 'traits_2_order', \@trait_display_names, {method => 'name'});
my @observed_name_order = map { $traits_2_order_name->{mapping}->{$_}->{name} } @{$traits_2_order_name->{transform}};
is_deeply(\@observed_name_order, \@expected_name_order, 'Order Trait Names by Name');

# Order Trait Names by Name, Treatment First
my $traits_2_order_name = $t->transform($schema, 'traits_2_order', \@trait_display_names, {method => 'name', treatment_first => 1});
my @observed_name_order = map { $traits_2_order_name->{mapping}->{$_}->{name} } @{$traits_2_order_name->{transform}};
is_deeply(\@observed_name_order, \@expected_name_treatment_first_order, 'Order Trait Names by Name with Treatment First');

# Order Trait Names by Synonym
my $traits_2_order_synonym = $t->transform($schema, 'traits_2_order', \@trait_display_names, {method => 'synonym'});
my @observed_synonym_order = map { $traits_2_order_synonym->{mapping}->{$_}->{name} } @{$traits_2_order_synonym->{transform}};
is_deeply(\@observed_synonym_order, \@expected_synonym_order, 'Order Trait Names by Synonym');

# Order Trait Names by Synonym, Treatment First
my $traits_2_order_synonym = $t->transform($schema, 'traits_2_order', \@trait_display_names, {method => 'synonym', treatment_first => 1});
my @observed_synonym_order = map { $traits_2_order_synonym->{mapping}->{$_}->{name} } @{$traits_2_order_synonym->{transform}};
is_deeply(\@observed_synonym_order, \@expected_synonym_treatment_first_order, 'Order Trait Names by Synonym with Treatment First');

# -----------------------------------------------------------------------------
# Cleanup

$f->clean_up_db();
done_testing();

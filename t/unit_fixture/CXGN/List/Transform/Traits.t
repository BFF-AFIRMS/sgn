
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

my $t = CXGN::List::Transform->new();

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

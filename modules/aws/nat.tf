# Private subnets egress through NAT gateways with static Elastic IPs.
#   nat_per_az = false: one NAT gateway in the first public subnet (cheapest)
#   nat_per_az = true:  one NAT gateway per AZ that has a public subnet; each
#                       private subnet routes through the NAT in its own AZ
# Index 0 is always the first public subnet's AZ, so switching modes keeps the
# existing NAT gateway.

locals {
  create_nat = var.enable_nat_gateway && length(local.public_subnets) > 0 && length(local.private_subnets) > 0

  # First public subnet in each AZ, in subnet-key order.
  public_keys_sorted = sort(keys(local.public_subnets))
  nat_azs            = distinct([for k in local.public_keys_sorted : local.subnet_az[k]])
  nat_subnet_keys    = [for az in local.nat_azs : [for k in local.public_keys_sorted : k if local.subnet_az[k] == az][0]]

  nat_count = local.create_nat ? (var.nat_per_az ? length(local.nat_azs) : 1) : 0

  # One private route table per NAT gateway (or one when NAT is off).
  private_rt_count = length(local.private_subnets) > 0 ? max(local.nat_count, 1) : 0

  # Route table for each private subnet: the NAT in its AZ, else the first.
  private_subnet_rt = {
    for k in keys(local.private_subnets) : k => (
      var.nat_per_az && local.create_nat && contains(local.nat_azs, local.subnet_az[k]) ? index(local.nat_azs, local.subnet_az[k]) : 0
    )
  }
}

resource "aws_eip" "nat" {
  count = local.nat_count

  region = var.region
  domain = "vpc"
  tags   = merge(local.tags, { Name = count.index == 0 ? "${local.name_prefix}-nat" : "${local.name_prefix}-nat-${local.nat_azs[count.index]}" })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  count = local.nat_count

  region        = var.region
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.this[local.nat_subnet_keys[count.index]].id
  tags          = merge(local.tags, { Name = count.index == 0 ? "${local.name_prefix}-nat" : "${local.name_prefix}-nat-${local.nat_azs[count.index]}" })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "private" {
  count = local.private_rt_count

  region = var.region
  vpc_id = aws_vpc.this.id
  tags   = merge(local.tags, { Name = count.index == 0 ? "${local.name_prefix}-private" : "${local.name_prefix}-private-${local.nat_azs[count.index]}" })
}

resource "aws_route" "private_nat" {
  count = local.nat_count

  region                 = var.region
  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[count.index].id
}

resource "aws_route_table_association" "private" {
  for_each = local.private_subnets

  region         = var.region
  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.private[local.private_subnet_rt[each.key]].id
}

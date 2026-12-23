output "volumes" {
  description = "Hetzner volume ID per enabled volume"
  value       = { for name, v in hcloud_volume.game : name => v.id }
}

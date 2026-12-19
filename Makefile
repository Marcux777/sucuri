# Run inside the container: docker compose exec dev make check
.PHONY: check

# every type and signature, checked by Bend; the only thing missing must be the laws that are still open
check:
	@n=$$(grep -c '^law ' sucuri.bend); out=$$(bend sucuri.bend --check-only 2>&1 || true); \
	if echo "$$out" | grep -qx "Error: $$n TODOs found."; then echo "ok   sucuri.bend: $$n contracts, all open"; \
	else echo "$$out"; exit 1; fi

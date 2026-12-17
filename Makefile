SHELL   := /bin/bash
CLUSTER := homelab
TF      := terraform -chdir=terraform
NODES    = $$(docker ps -aq --filter label=io.x-k8s.kind.cluster=$(CLUSTER))

TS_DIR   = .homelab/tailscale

.PHONY: up down apply destroy status ca trust-ca passwords token check tailscale-login tailscale-secret couchdb-secret windows-usb

up: ## Start the lab (create on first run, resume after `make down`)
	@if [ -n "$(NODES)" ]; then \
		echo "Starting stopped cluster..."; docker start $(NODES) >/dev/null; \
		until kubectl get --raw /readyz >/dev/null 2>&1; do sleep 3; done; \
		kubectl wait --for=condition=Ready nodes --all --timeout=180s; \
	else \
		$(TF) init -input=false && \
		$(TF) apply -auto-approve -input=false -target=kind_cluster.lab && \
		$(MAKE) --no-print-directory tailscale-secret && \
		$(TF) apply -auto-approve -input=false && \
		$(MAKE) --no-print-directory couchdb-secret; \
	fi
	@kubectl wait --for=condition=Ready pods --all -A --field-selector=status.phase!=Succeeded --timeout=600s >/dev/null && \
		echo "Lab is up: https://home.lab.localhost"

down: ## Stop the lab, free RAM, keep everything
	@docker stop $(NODES) >/dev/null && echo "Lab stopped."

apply: tailscale-secret ## After editing files in k8s/ or terraform/: send the changes to the lab
	@$(TF) apply -auto-approve -input=false | grep -E 'Apply complete|Error' || true
	@$(MAKE) --no-print-directory couchdb-secret
	@kubectl -n homepage rollout restart deploy/homepage >/dev/null && echo "Homepage restarted (reads its config again)"

destroy: ## Delete the cluster completely
	$(TF) destroy -auto-approve -input=false

status: ## Nodes, pods, RAM
	@kubectl get nodes && echo && kubectl get pods -A && echo && kubectl top nodes

ca: ## Save the lab CA cert to .homelab/lab-ca.crt
	@mkdir -p .homelab && kubectl -n cert-manager get secret lab-ca -o jsonpath='{.data.ca\.crt}' | base64 -d > .homelab/lab-ca.crt && echo ".homelab/lab-ca.crt"

trust-ca: ca ## Trust the lab CA in system, Chrome, Firefox (re-run after destroy + up: new CA)
	sudo install -m 644 .homelab/lab-ca.crt /usr/local/share/ca-certificates/homelab-ca.crt
	sudo update-ca-certificates
	@for db in $$HOME/.pki/nssdb $$(find $$HOME/.mozilla/firefox $$HOME/.config/mozilla/firefox -maxdepth 2 -name cert9.db -printf '%h\n' 2>/dev/null); do \
		certutil -d sql:$$db -D -n "Homelab CA" >/dev/null 2>&1; \
		certutil -d sql:$$db -A -t "C,," -n "Homelab CA" -i .homelab/lab-ca.crt && echo "trusted in $$db"; \
	done

passwords: ## Grafana and Obsidian sync logins
	@echo "Grafana  admin / $$(kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d)"
	@echo "CouchDB  admin / $$(kubectl -n obsidian get secret couchdb -o jsonpath='{.data.password}' | base64 -d)"

token: ## Login token for Headlamp (never expires; Headlamp remembers it)
	@kubectl -n headlamp get secret lab-admin-token -o jsonpath='{.data.token}' | base64 -d && echo

tailscale-login: ## Save your Tailscale OAuth client (asked once, never shown), then turn Tailscale on
	@mkdir -p $(TS_DIR) && chmod 700 $(TS_DIR)
	@read -p "OAuth client ID: " id && printf '%s' "$$id" > $(TS_DIR)/client_id
	@read -s -p "OAuth client secret (hidden): " s && printf '%s' "$$s" > $(TS_DIR)/client_secret && echo
	@chmod 600 $(TS_DIR)/client_id $(TS_DIR)/client_secret
	@$(MAKE) --no-print-directory apply

tailscale-secret: # put the saved OAuth client into the cluster (skipped if not logged in)
	@if [ -f $(TS_DIR)/client_secret ]; then \
		kubectl create namespace tailscale --dry-run=client -o yaml | kubectl apply -f - >/dev/null && \
		kubectl -n tailscale create secret generic operator-oauth \
			--from-file=client_id=$(TS_DIR)/client_id --from-file=client_secret=$(TS_DIR)/client_secret \
			--dry-run=client -o yaml | kubectl apply -f - >/dev/null; \
	fi

couchdb-secret: # make the Obsidian sync login once (random password, stays in the cluster)
	@kubectl -n obsidian get secret couchdb >/dev/null 2>&1 || \
		kubectl -n obsidian create secret generic couchdb --from-literal=user=admin --from-literal=password=$$(openssl rand -hex 24) >/dev/null

check: ## Terraform format + validate
	$(TF) fmt -check -recursive
	$(TF) init -backend=false -input=false >/dev/null && $(TF) validate

windows-usb: ## Windows 11 install USB: make windows-usb ISO=win11.iso DISK=/dev/sdX [MACHINE=main-pc]
	@[ -n "$(ISO)" ] && [ -n "$(DISK)" ] || { echo "Use: make windows-usb ISO=win11.iso DISK=/dev/sdX [MACHINE=main-pc]"; exit 1; }
	sudo windows/make-usb.sh "$(ISO)" "$(DISK)" "$(or $(MACHINE),main-pc)"

# Local s3 server running in docker desktop kubernetes cluster, using s3proxy
s3-local-up:
	kubectl config use-context docker-desktop
	kubectl create secret generic s3-west-credentials \
		--from-literal=access-key-id="$$(aws configure get aws_access_key_id --profile local)" \
		--from-literal=secret-access-key="$$(aws configure get aws_secret_access_key --profile local)" \
		--from-literal=endpoint="http://s3proxy-service:9000" \
		--dry-run=client -o yaml | kubectl apply -f -
	kubectl apply -f s3proxy-deployment.yaml
	# Wait for deployment to be ready
	kubectl wait --for=condition=available --timeout=300s deployment/s3proxy-deployment
	kubectl get deployment
	aws --profile=local s3 ls
	kubectl logs -l app=s3proxy

s3-local-down:
	kubectl delete -f s3proxy-deployment.yaml
	kubectl delete secret s3-west-credentials

s3-local-logs:
	kubectl logs -f deployment/s3proxy-deployment -f

s3-local-test:
	aws --profile=braingeneers s3 ls s3://braingeneers/
	aws --profile=local s3 ls "s3://braingeneers/personal/$$USER/"
	echo "hello from s3proxy" | aws --profile=local s3 cp - "s3://braingeneers/personal/$$USER/.s3proxy-test"
	aws --profile=local s3 cp "s3://braingeneers/personal/$$USER/.s3proxy-test" -
	aws --profile=local s3 rm "s3://braingeneers/personal/$$USER/.s3proxy-test"
	@echo "=== PASS: local host access ==="

run-local-s3-job:
	kubectl config use-context docker-desktop
	envsubst < s3-job.yaml | kubectl apply -f -
	kubectl wait --for=condition=complete --timeout=120s job/test-s3-job
	kubectl logs job/test-s3-job
	kubectl delete job/test-s3-job

# Configure secrets so we can run the exact same job on nautilus cluster
s3-braingeneers-test:
	aws --profile=braingeneers s3 ls s3://braingeneers/
	aws --profile=braingeneers s3 ls "s3://braingeneers/personal/$$USER/"
	echo "hello from s3proxy" | aws --profile=braingeneers s3 cp - "s3://braingeneers/personal/$$USER/.s3proxy-test"
	aws --profile=braingeneers s3 cp "s3://braingeneers/personal/$$USER/.s3proxy-test" -
	aws --profile=braingeneers s3 rm "s3://braingeneers/personal/$$USER/.s3proxy-test"
	@echo "=== PASS: braingeneers host access ==="

update-braingeneers-secret:
	kubectl config use-context nautilus
	kubectl create secret generic s3-west-credentials \
		--from-literal=access-key-id="$$(aws configure get aws_access_key_id --profile braingeneers)" \
		--from-literal=secret-access-key="$$(aws configure get aws_secret_access_key --profile braingeneers)" \
		--from-literal=endpoint="http://rook-ceph-rgw-nautiluss3.rook" \
		--dry-run=client -o yaml | kubectl apply -f -

run-braingeneers-s3-job:
	kubectl config use-context nautilus
	envsubst < s3-job.yaml | kubectl apply -f -
	kubectl wait --for=condition=complete --timeout=120s job/test-s3-job
	kubectl logs job/test-s3-job
	kubectl delete job/test-s3-job
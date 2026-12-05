Feature: A Jekyll project on Docker Compose, Podman and Kubernetes
  The builder builds on DDEV by default, and with --runtime on Docker Compose, Podman or a Kubernetes cluster. A project
  built there has the row a DDEV project has: its state, its own address and the runtime's menu, and its site
  is built and served from the official Ruby image.

  # Each scenario drives a real project of that runtime, built with cmd-jekyll-project.sh --runtime: the first running
  # one the workspace holds. Without one it is skipped, with the reason. In the plugin's CI the Docker Compose project is
  # the one the manifest's featuresSite builds: ci-jekyll.

  @needs-runtime-docker @needs-platform-jekyll
  Scenario: A Jekyll project built on Docker Compose runs at its own address, with the DOCKER menu
    Given I am on the folder of the "docker" site
     Then the row of the "docker" site should show "Running"
      And the row of the "docker" site should link to the address of its runtime
      And the address of the "docker" site should answer
      And the row of the "docker" site should carry the "DOCKER" menu and no DDEV menu

  # The demo site's about page: built and served.
  @needs-runtime-docker @needs-platform-jekyll
  Scenario: Jekyll on Docker Compose serves its notes
    Given I am on the folder of the "docker" site
     When I open "/about/" on the "docker" site
     Then "body" should contain text "Webship Field Station is made up" within 30 seconds

  @needs-runtime-podman @needs-platform-jekyll
  Scenario: A Jekyll project built on Podman runs at its own address, with the PODMAN menu
    Given I am on the folder of the "podman" site
     Then the row of the "podman" site should show "Running"
      And the row of the "podman" site should link to the address of its runtime
      And the address of the "podman" site should answer
      And the row of the "podman" site should carry the "PODMAN" menu and no DDEV menu

  @needs-runtime-podman @needs-platform-jekyll
  Scenario: Jekyll on Podman serves its notes
    Given I am on the folder of the "podman" site
     When I open "/about/" on the "podman" site
     Then "body" should contain text "Webship Field Station is made up" within 30 seconds

  @needs-runtime-kubernetes @needs-platform-jekyll
  Scenario: A Jekyll project built on Kubernetes runs at the address of its node, with the K8S menu
    Given I am on the folder of the "kubernetes" site
     Then the row of the "kubernetes" site should show "Running"
      And the row of the "kubernetes" site should link to the address of its runtime
      And the address of the "kubernetes" site should answer
      And the row of the "kubernetes" site should carry the "K8S" menu and no DDEV menu

  @needs-runtime-kubernetes @needs-platform-jekyll
  Scenario: Jekyll on Kubernetes serves its notes
    Given I am on the folder of the "kubernetes" site
     When I open "/about/" on the "kubernetes" site
     Then "body" should contain text "Webship Field Station is made up" within 30 seconds

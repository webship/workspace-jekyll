Feature: The Jekyll plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Jekyll builder and its two build commands,
  each AI folder lists the items of its kind the plugin ships, and the Plugins page lists the plugin with what it ships.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Jekyll"
     When I go to "/settings/plugin/jekyll"
     Then I should see "@webship.co/workspace-jekyll"
      And I should see "cmd-jekyll-project.sh"
      And I should see "cmd-jekyll-rebuild.sh"
      And I should see "jekyll-builder"

  Scenario: A sites folder offers the Jekyll builder
    Given I am on "/dev"
     Then "option[value='cmd-jekyll-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=jekyll-"
     Then I should see "jekyll-builder"
      And I should see "jekyll-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=jekyll-scenarios"
     Then I should see "jekyll-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=jekyll-test"
     Then I should see "jekyll-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=jekyll-"
     Then I should see "jekyll-build-and-test"
      And I should see "jekyll-scenarios-for-a-project"

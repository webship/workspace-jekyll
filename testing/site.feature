Feature: The Jekyll site
  As a reader of the site
  I want its pages to name the site's own address and every internal link to answer
  So that I know that the site is built for where it is served

  Scenario: The home page names the site's own address and asks no other site
    Given I am on the homepage
    Then the static site page should have its own canonical address
    And the static site page should carry structured data of type "WebSite"
    And the static site should make no outside requests

  Scenario: Every internal link answers
    Given I am on the homepage
    Then every internal link of the static site should answer 200, skipping off-site and fragment-only links

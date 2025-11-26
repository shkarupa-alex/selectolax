"""Tests for CSS styles functionality."""

from selectolax.lexbor import LexborHTMLParser


class TestBasicStyles:
    """Tests for basic style parsing."""

    def test_inline_style_only(self):
        """Test parsing inline style attribute."""
        html = "<div style='width: 100px; color: blue'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert "width" in styles
        assert styles["width"] == "100px"
        assert styles["color"] == "blue"

    def test_style_element_only(self):
        """Test parsing styles from <style> element."""
        html = """
        <style>
            div { background: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        # background shorthand expands to background-color for simple colors
        assert "background-color" in styles
        assert styles["background-color"] == "red"

    def test_class_selector_styles(self):
        """Test styles applied via class selector."""
        html = """
        <style>
            .highlight { background: yellow; padding: 5px }
        </style>
        <div class="highlight"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".highlight")
        styles = node.raw_styles
        # background shorthand expands to background-color for simple colors
        assert "background-color" in styles
        assert styles["background-color"] == "yellow"
        # padding shorthand expands to individual properties
        assert styles["padding-top"] == "5px"
        assert styles["padding-right"] == "5px"

    def test_id_selector_styles(self):
        """Test styles applied via ID selector."""
        html = """
        <style>
            #main { font-size: 20px }
        </style>
        <div id="main"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("#main")
        styles = node.raw_styles
        assert "font-size" in styles
        assert styles["font-size"] == "20px"


class TestCascadeOrder:
    """Tests for CSS cascade and specificity."""

    def test_later_declaration_wins(self):
        """Test that later declarations override earlier ones."""
        html = """
        <style>
            div { color: red }
            div { color: blue }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

    def test_class_beats_element(self):
        """Test that class selector beats element selector."""
        html = """
        <style>
            div { color: red }
            .test { color: green }
        </style>
        <div class="test"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "green"

    def test_id_beats_class(self):
        """Test that ID selector beats class selector."""
        html = """
        <style>
            .test { color: green }
            #unique { color: purple }
        </style>
        <div id="unique" class="test"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "purple"

    def test_inline_beats_id(self):
        """Test that inline styles beat ID selector."""
        html = """
        <style>
            #unique { color: purple }
        </style>
        <div id="unique" style="color: orange"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "orange"

    def test_important_beats_inline(self):
        """Test that !important beats inline styles."""
        html = """
        <style>
            div { color: red !important }
        </style>
        <div style="color: blue"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("color") == "red"


class TestMultipleStyleElements:
    """Tests for multiple <style> elements."""

    def test_multiple_style_elements(self):
        """Test styles from multiple <style> elements."""
        html = """
        <style>
            div { width: 100px }
        </style>
        <style>
            div { height: 50px }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("width") == "100px"
        assert styles.get("height") == "50px"

    def test_later_style_element_wins(self):
        """Test that later <style> element overrides earlier one."""
        html = """
        <style>
            div { color: red }
        </style>
        <style>
            div { color: blue }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"


class TestComplexSelectors:
    """Tests for complex CSS selectors."""

    def test_descendant_selector(self):
        """Test descendant selector styles."""
        html = """
        <style>
            .parent div { color: blue }
        </style>
        <div class="parent">
            <div class="child"></div>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".child")
        assert node.raw_styles.get("color") == "blue"

    def test_combined_class_selector(self):
        """Test combined class selector."""
        html = """
        <style>
            .a.b { color: green }
        </style>
        <div class="a b"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "green"


class TestEdgeCases:
    """Tests for edge cases."""

    def test_non_element_node(self):
        """Test that non-element nodes return empty dict."""
        html = "<div>text node</div>"
        tree = LexborHTMLParser(html)
        div = tree.css_first("div")
        text_node = div.first_child
        assert text_node.raw_styles == {}

    def test_no_styles(self):
        """Test element with no styles returns empty dict."""
        html = "<div></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles == {}

    def test_empty_style_element(self):
        """Test empty <style> element doesn't break."""
        html = "<style></style><div></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles == {}

    def test_invalid_css_ignored(self):
        """Test that invalid CSS is gracefully ignored."""
        html = """
        <style>
            div { color: red; invalid-property: }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert "color" in styles


class TestUserProvidedExample:
    """Test the exact example from the user's issue."""

    def test_user_example(self):
        """Test the exact example from the issue."""
        html = """
        <style>
            .abc {background: black}
            div {background: white; width: 5pt; height: 200px !important}
        </style>
        <div style='padding: 10px;'>
            <div class="abc"></div>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div.abc")
        styles = node.raw_styles

        # .abc class overrides div element selector for background
        # background shorthand expands to background-color for simple colors
        assert styles.get("background-color") == "black"

        # These come from the div selector
        assert styles.get("width") == "5pt"
        assert styles.get("height") == "200px"


class TestInheritance:
    """Tests for CSS inheritance."""

    def test_child_inherits_parent_color(self):
        """Test that parent styles are inherited by children."""
        html = """
        <style>
            div { color: red }
        </style>
        <div>Hello <b>World</b></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("b")
        styles = node.raw_styles
        assert styles.get("color") == "red"

    def test_deep_inheritance(self):
        """Test inheritance works through multiple levels."""
        html = """
        <style>
            .parent { font-family: Arial; color: blue }
        </style>
        <div class="parent">
            <div>
                <span>
                    <b>Deep text</b>
                </span>
            </div>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("b")
        styles = node.raw_styles
        assert styles.get("color") == "blue"
        assert styles.get("font-family") == "Arial"

    def test_child_overrides_inherited(self):
        """Test that child can override inherited styles."""
        html = """
        <style>
            .parent { color: red }
            .child { color: blue }
        </style>
        <div class="parent">
            <span class="child">Text</span>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".child")
        styles = node.raw_styles
        assert styles.get("color") == "blue"

    def test_non_inherited_properties_not_inherited(self):
        """Test that non-inherited properties are not inherited."""
        html = """
        <style>
            div { margin: 10px; padding: 20px; background: red }
        </style>
        <div><span>Text</span></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("span")
        styles = node.raw_styles
        # These properties should NOT be inherited
        assert styles.get("margin") is None
        assert styles.get("padding") is None
        assert styles.get("background") is None


class TestLazyInitialization:
    """Tests for lazy CSSOM initialization."""

    def test_css_not_initialized_on_parse(self):
        """Test that CSS is NOT initialized when document is parsed."""
        html = """
        <style>
            div { color: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        assert tree._css_initialized is False

    def test_css_not_initialized_on_other_operations(self):
        """Test that CSS is NOT initialized when accessing other node properties."""
        html = """
        <style>
            div { color: red }
        </style>
        <div id="test" class="foo">Hello</div>
        """
        tree = LexborHTMLParser(html)

        node = tree.css_first("div")
        _ = node.tag
        _ = node.attributes
        _ = node.html
        _ = node.text()
        _ = node.id
        _ = tree.css("div")
        _ = tree.body
        _ = tree.head

        assert tree._css_initialized is False

    def test_css_initialized_on_raw_styles_access(self):
        """Test that CSS IS initialized when raw_styles property is accessed."""
        html = """
        <style>
            div { color: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        assert tree._css_initialized is False
        _ = node.raw_styles
        assert tree._css_initialized is True

    def test_css_initialized_on_eval_styles_access(self):
        """Test that CSS IS initialized when eval_styles property is accessed."""
        html = """
        <style>
            div { color: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        assert tree._css_initialized is False
        _ = node.eval_styles
        assert tree._css_initialized is True


class TestValueNormalization:
    """Tests for value normalization with eval_styles."""

    def test_normalize_size_px(self):
        """Test that px values are converted to floats."""
        html = "<div style='width: 100px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.eval_styles.get("width") == 100.0

    def test_normalize_size_inch(self):
        """Test that inch values are converted to px (1in = 96px)."""
        html = "<div style='width: 1in'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.eval_styles.get("width") == 96.0

    def test_normalize_size_cm(self):
        """Test that cm values are converted to px."""
        html = "<div style='width: 2.54cm'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        # 2.54cm = 1in = 96px
        assert abs(node.eval_styles.get("width") - 96.0) < 0.1

    def test_normalize_size_pt(self):
        """Test that pt values are converted to px (72pt = 96px)."""
        html = "<div style='font-size: 12pt'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        # 12pt = 12 * (96/72) = 16px
        assert node.eval_styles.get("font-size") == 16.0

    def test_normalize_font_weight_bold(self):
        """Test that bold is converted to 700."""
        html = "<div style='font-weight: bold'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.eval_styles.get("font-weight") == 700

    def test_normalize_font_weight_normal(self):
        """Test that normal is converted to 400."""
        html = "<div style='font-weight: normal'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.eval_styles.get("font-weight") == 400

    def test_normalize_color_keyword(self):
        """Test that color keywords are converted to hex."""
        html = "<div style='color: red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.eval_styles.get("color") == "#ff0000"

    def test_no_normalize_in_raw_styles(self):
        """Test that raw_styles returns original string values."""
        html = "<div style='color: red; font-weight: bold; width: 1in'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("color") == "red"
        assert styles.get("font-weight") == "bold"
        assert styles.get("width") == "1in"


class TestScreenSize:
    """Tests for screen_size parameter and viewport units."""

    def test_default_screen_size(self):
        """Test default screen_size is 1024."""
        html = "<div style='width: 50vw'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        # 50vw at 1024 = 512px
        assert node.eval_styles.get("width") == 512.0

    def test_custom_screen_size(self):
        """Test custom screen_size in constructor."""
        html = "<div style='width: 50vw'></div>"
        tree = LexborHTMLParser(html, screen_size=800)
        node = tree.css_first("div")
        # 50vw at 800 = 400px
        assert node.eval_styles.get("width") == 400.0

    def test_vh_uses_screen_size(self):
        """Test vh unit uses screen_size with assumed aspect ratio."""
        html = "<div style='height: 100vh'></div>"
        tree = LexborHTMLParser(html, screen_size=1024)
        node = tree.css_first("div")
        # 100vh with 16:9 aspect = 1024 * 9/16 = 576px
        assert node.eval_styles.get("height") == 576.0

    def test_vmin_vmax(self):
        """Test vmin and vmax units."""
        html = "<div style='width: 10vmin; height: 10vmax'></div>"
        tree = LexborHTMLParser(html, screen_size=1024)
        node = tree.css_first("div")
        # At 1024x576 (16:9): vmin=576, vmax=1024
        assert node.eval_styles.get("width") == 57.6  # 10% of 576
        assert node.eval_styles.get("height") == 102.4  # 10% of 1024


class TestStylesCaching:
    """Tests for styles property caching."""

    def test_raw_styles_cached(self):
        """Test that raw_styles is cached."""
        html = "<style>div { color: red }</style><div></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        result1 = node.raw_styles
        result2 = node.raw_styles
        assert result1 == result2

    def test_eval_styles_cached(self):
        """Test that eval_styles is cached."""
        html = "<div style='color: red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        result1 = node.eval_styles
        result2 = node.eval_styles
        assert result1 == result2

    def test_cache_returns_copy(self):
        """Test that cached results return copies."""
        html = "<div style='color: red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        result1 = node.raw_styles
        result2 = node.raw_styles

        result1["new_prop"] = "value"
        assert "new_prop" not in result2


class TestMediaQueries:
    """Tests for @media query support.

    Media queries are preprocessed based on the parser's screen_size parameter:
    - Matching @media rules have their contents unwrapped
    - Non-matching @media rules are removed entirely
    """

    def test_min_width_matches(self):
        """Test that min-width media query matches when screen is large enough."""
        html = """
        <style>
            div { color: blue }
            @media (min-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # Default screen_size is 1024, which is >= 800
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        # @media matches, so red overrides blue
        assert node.raw_styles.get("color") == "red"

    def test_min_width_does_not_match(self):
        """Test that min-width media query doesn't match when screen is too small."""
        html = """
        <style>
            div { color: blue }
            @media (min-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # screen_size=600 is < 800, so media query doesn't match
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")

        # @media doesn't match, so blue is kept
        assert node.raw_styles.get("color") == "blue"

    def test_max_width_matches(self):
        """Test that max-width media query matches when screen is small enough."""
        html = """
        <style>
            div { color: blue }
            @media (max-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # screen_size=600 is <= 800, so media query matches
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")

        assert node.raw_styles.get("color") == "red"

    def test_max_width_does_not_match(self):
        """Test that max-width media query doesn't match when screen is too large."""
        html = """
        <style>
            div { color: blue }
            @media (max-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # Default screen_size=1024 is > 800, so media query doesn't match
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        assert node.raw_styles.get("color") == "blue"

    def test_min_and_max_width_combined(self):
        """Test combined min-width and max-width conditions."""
        html = """
        <style>
            div { color: blue }
            @media (min-width: 600px) and (max-width: 1200px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # screen_size=800 is between 600 and 1200
        tree = LexborHTMLParser(html, screen_size=800)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

        # screen_size=400 is < 600, doesn't match
        tree = LexborHTMLParser(html, screen_size=400)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

        # screen_size=1400 is > 1200, doesn't match
        tree = LexborHTMLParser(html, screen_size=1400)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

    def test_media_print_ignored(self):
        """Test that @media print is ignored (doesn't match screen)."""
        html = """
        <style>
            div { color: black }
            @media print {
                div { color: gray }
            }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        # @media print is for printing, not screen
        assert node.raw_styles.get("color") == "black"

    def test_media_screen_matches(self):
        """Test that @media screen always matches."""
        html = """
        <style>
            div { color: blue }
            @media screen {
                div { color: red }
            }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")

        assert node.raw_styles.get("color") == "red"

    def test_media_screen_with_width(self):
        """Test @media screen and (min-width: ...)."""
        html = """
        <style>
            div { color: blue }
            @media screen and (min-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # screen_size=1024 matches
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

        # screen_size=600 doesn't match
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

    def test_multiple_breakpoints(self):
        """Test multiple breakpoint media queries."""
        html = """
        <style>
            div { font-size: 14px }
            @media (min-width: 480px) { div { font-size: 16px } }
            @media (min-width: 768px) { div { font-size: 18px } }
            @media (min-width: 1024px) { div { font-size: 20px } }
        </style>
        <div></div>
        """
        # Mobile: only base style
        tree = LexborHTMLParser(html, screen_size=320)
        node = tree.css_first("div")
        assert node.raw_styles.get("font-size") == "14px"

        # Small tablet: first breakpoint
        tree = LexborHTMLParser(html, screen_size=500)
        node = tree.css_first("div")
        assert node.raw_styles.get("font-size") == "16px"

        # Tablet: second breakpoint
        tree = LexborHTMLParser(html, screen_size=800)
        node = tree.css_first("div")
        assert node.raw_styles.get("font-size") == "18px"

        # Desktop: all breakpoints match, last one wins
        tree = LexborHTMLParser(html, screen_size=1200)
        node = tree.css_first("div")
        assert node.raw_styles.get("font-size") == "20px"

    def test_comma_separated_media_queries(self):
        """Test comma-separated media queries (OR logic)."""
        html = """
        <style>
            div { color: blue }
            @media (max-width: 400px), (min-width: 1000px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # screen_size=300 matches first condition
        tree = LexborHTMLParser(html, screen_size=300)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

        # screen_size=600 matches neither
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

        # screen_size=1200 matches second condition
        tree = LexborHTMLParser(html, screen_size=1200)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

    def test_nested_media_queries(self):
        """Test that nested media queries are processed correctly."""
        html = """
        <style>
            div { color: blue }
            @media (min-width: 600px) {
                div { color: green }
                @media (min-width: 1000px) {
                    div { color: red }
                }
            }
        </style>
        <div></div>
        """
        # screen_size=400: neither matches
        tree = LexborHTMLParser(html, screen_size=400)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

        # screen_size=800: outer matches, inner doesn't
        tree = LexborHTMLParser(html, screen_size=800)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "green"

        # screen_size=1200: both match
        tree = LexborHTMLParser(html, screen_size=1200)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

    def test_media_query_em_units(self):
        """Test that em units in media queries are converted (1em = 16px)."""
        html = """
        <style>
            div { color: blue }
            @media (min-width: 50em) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        # 50em = 800px; screen_size=1024 matches
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

        # screen_size=600 < 800px, doesn't match
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "blue"

    def test_media_all_matches(self):
        """Test that @media all always matches."""
        html = """
        <style>
            div { color: blue }
            @media all {
                div { color: red }
            }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

    def test_media_only_screen(self):
        """Test that 'only screen' is handled like 'screen'."""
        html = """
        <style>
            div { color: blue }
            @media only screen and (min-width: 800px) {
                div { color: red }
            }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

    def test_media_not_print(self):
        """Test that 'not print' matches screen."""
        html = """
        <style>
            div { color: blue }
            @media not print {
                div { color: red }
            }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"

    def test_css_without_media_queries_unchanged(self):
        """Test that CSS without media queries works normally."""
        html = """
        <style>
            div { color: blue; font-size: 20px }
            .special { color: red }
        </style>
        <div class="special"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        assert node.raw_styles.get("color") == "red"
        assert node.raw_styles.get("font-size") == "20px"

    def test_complex_selectors_in_media_query(self):
        """Test that complex selectors inside media queries work."""
        html = """
        <style>
            .container .item { color: blue }
            @media (min-width: 800px) {
                .container .item { color: red }
                .container .item:hover { color: green }
            }
        </style>
        <div class="container">
            <span class="item"></span>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".item")
        assert node.raw_styles.get("color") == "red"


class TestShorthandExpansion:
    """Tests for CSS shorthand property expansion."""

    def test_padding_single_value(self):
        """Test padding with single value expands to all four sides."""
        html = "<div style='padding: 10px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "10px"
        assert styles.get("padding-right") == "10px"
        assert styles.get("padding-bottom") == "10px"
        assert styles.get("padding-left") == "10px"
        assert "padding" not in styles

    def test_padding_two_values(self):
        """Test padding with two values: top/bottom, right/left."""
        html = "<div style='padding: 10px 20px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "10px"
        assert styles.get("padding-right") == "20px"
        assert styles.get("padding-bottom") == "10px"
        assert styles.get("padding-left") == "20px"

    def test_padding_three_values(self):
        """Test padding with three values: top, right/left, bottom."""
        html = "<div style='padding: 10px 20px 30px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "10px"
        assert styles.get("padding-right") == "20px"
        assert styles.get("padding-bottom") == "30px"
        assert styles.get("padding-left") == "20px"

    def test_padding_four_values(self):
        """Test padding with four values: top, right, bottom, left."""
        html = "<div style='padding: 10px 20px 30px 40px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "10px"
        assert styles.get("padding-right") == "20px"
        assert styles.get("padding-bottom") == "30px"
        assert styles.get("padding-left") == "40px"

    def test_margin_expansion(self):
        """Test margin shorthand expansion."""
        html = "<div style='margin: 5px 10px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("margin-top") == "5px"
        assert styles.get("margin-right") == "10px"
        assert styles.get("margin-bottom") == "5px"
        assert styles.get("margin-left") == "10px"

    def test_padding_with_zero(self):
        """Test padding expansion with zero values."""
        html = "<div style='padding: 0 30px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "0"
        assert styles.get("padding-right") == "30px"
        assert styles.get("padding-bottom") == "0"
        assert styles.get("padding-left") == "30px"

    def test_shorthand_override_by_longhand(self):
        """Test that longhand properties override expanded shorthand values."""
        html = """
        <style>
            div { padding: 0 30px }
            @media (min-width: 800px) { div { padding-right: 0 } }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html, screen_size=1024)
        node = tree.css_first("div")
        styles = node.eval_styles
        assert styles.get("padding-top") == 0.0
        assert styles.get("padding-right") == 0.0  # Overridden by media query
        assert styles.get("padding-bottom") == 0.0
        assert styles.get("padding-left") == 30.0

    def test_shorthand_no_override_when_media_doesnt_match(self):
        """Test shorthand expansion when media query doesn't match."""
        html = """
        <style>
            div { padding: 0 30px }
            @media (min-width: 800px) { div { padding-right: 0 } }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html, screen_size=600)
        node = tree.css_first("div")
        styles = node.eval_styles
        assert styles.get("padding-top") == 0.0
        assert styles.get("padding-right") == 30.0  # Not overridden
        assert styles.get("padding-bottom") == 0.0
        assert styles.get("padding-left") == 30.0

    def test_border_width_expansion(self):
        """Test border-width shorthand expansion."""
        html = "<div style='border-width: 1px 2px 3px 4px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-width") == "1px"
        assert styles.get("border-right-width") == "2px"
        assert styles.get("border-bottom-width") == "3px"
        assert styles.get("border-left-width") == "4px"

    def test_border_style_expansion(self):
        """Test border-style shorthand expansion."""
        html = "<div style='border-style: solid dashed'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-style") == "solid"
        assert styles.get("border-right-style") == "dashed"
        assert styles.get("border-bottom-style") == "solid"
        assert styles.get("border-left-style") == "dashed"

    def test_border_color_expansion(self):
        """Test border-color shorthand expansion."""
        html = "<div style='border-color: red blue green yellow'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-color") == "red"
        assert styles.get("border-right-color") == "blue"
        assert styles.get("border-bottom-color") == "green"
        assert styles.get("border-left-color") == "yellow"

    def test_border_shorthand_expansion(self):
        """Test border shorthand expansion."""
        html = "<div style='border: 1px solid red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-width") == "1px"
        assert styles.get("border-top-style") == "solid"
        assert styles.get("border-top-color") == "red"
        assert styles.get("border-left-width") == "1px"

    def test_border_radius_single_value(self):
        """Test border-radius single value expansion."""
        html = "<div style='border-radius: 5px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-left-radius") == "5px"
        assert styles.get("border-top-right-radius") == "5px"
        assert styles.get("border-bottom-right-radius") == "5px"
        assert styles.get("border-bottom-left-radius") == "5px"

    def test_border_radius_four_values(self):
        """Test border-radius four values expansion."""
        html = "<div style='border-radius: 1px 2px 3px 4px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("border-top-left-radius") == "1px"
        assert styles.get("border-top-right-radius") == "2px"
        assert styles.get("border-bottom-right-radius") == "3px"
        assert styles.get("border-bottom-left-radius") == "4px"

    def test_gap_shorthand(self):
        """Test gap shorthand expansion."""
        html = "<div style='gap: 10px 20px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("row-gap") == "10px"
        assert styles.get("column-gap") == "20px"

    def test_gap_single_value(self):
        """Test gap shorthand with single value."""
        html = "<div style='gap: 15px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("row-gap") == "15px"
        assert styles.get("column-gap") == "15px"

    def test_flex_shorthand_single_number(self):
        """Test flex shorthand with single number."""
        html = "<div style='flex: 2'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("flex-grow") == "2"
        assert styles.get("flex-shrink") == "1"
        assert styles.get("flex-basis") == "0"

    def test_flex_shorthand_none(self):
        """Test flex: none shorthand."""
        html = "<div style='flex: none'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("flex-grow") == "0"
        assert styles.get("flex-shrink") == "0"
        assert styles.get("flex-basis") == "auto"

    def test_flex_shorthand_auto(self):
        """Test flex: auto shorthand."""
        html = "<div style='flex: auto'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("flex-grow") == "1"
        assert styles.get("flex-shrink") == "1"
        assert styles.get("flex-basis") == "auto"

    def test_overflow_shorthand(self):
        """Test overflow shorthand expansion."""
        html = "<div style='overflow: hidden scroll'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("overflow-x") == "hidden"
        assert styles.get("overflow-y") == "scroll"

    def test_overflow_single_value(self):
        """Test overflow shorthand with single value."""
        html = "<div style='overflow: auto'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("overflow-x") == "auto"
        assert styles.get("overflow-y") == "auto"

    def test_background_color_expansion(self):
        """Test background shorthand with simple color."""
        html = "<div style='background: red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("background-color") == "red"

    def test_background_hex_color(self):
        """Test background shorthand with hex color."""
        html = "<div style='background: #ff0000'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("background-color") == "#ff0000"

    def test_background_rgb_color(self):
        """Test background shorthand with rgb color."""
        html = "<div style='background: rgb(255, 0, 0)'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("background-color") == "rgb(255, 0, 0)"

    def test_outline_shorthand(self):
        """Test outline shorthand expansion."""
        html = "<div style='outline: 2px solid blue'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("outline-width") == "2px"
        assert styles.get("outline-style") == "solid"
        assert styles.get("outline-color") == "blue"

    def test_flex_flow_shorthand(self):
        """Test flex-flow shorthand expansion."""
        html = "<div style='flex-flow: column wrap'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("flex-direction") == "column"
        assert styles.get("flex-wrap") == "wrap"

    def test_text_decoration_shorthand(self):
        """Test text-decoration shorthand expansion."""
        html = "<div style='text-decoration: underline wavy red'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("text-decoration-line") == "underline"
        assert styles.get("text-decoration-style") == "wavy"
        assert styles.get("text-decoration-color") == "red"

    def test_list_style_shorthand(self):
        """Test list-style shorthand expansion."""
        html = "<ul style='list-style: square inside'></ul>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("ul")
        styles = node.raw_styles
        assert styles.get("list-style-type") == "square"
        assert styles.get("list-style-position") == "inside"

    def test_style_element_shorthand_expansion(self):
        """Test shorthand expansion from <style> element."""
        html = """
        <style>
            .box { margin: 10px 20px; padding: 5px }
        </style>
        <div class="box"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".box")
        styles = node.raw_styles
        assert styles.get("margin-top") == "10px"
        assert styles.get("margin-right") == "20px"
        assert styles.get("padding-top") == "5px"
        assert styles.get("padding-left") == "5px"

    def test_shorthand_with_eval_styles(self):
        """Test that shorthand expansion works with eval_styles normalization."""
        html = "<div style='padding: 10px 20px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.eval_styles
        assert styles.get("padding-top") == 10.0
        assert styles.get("padding-right") == 20.0
        assert styles.get("padding-bottom") == 10.0
        assert styles.get("padding-left") == 20.0

    def test_complex_shorthand_cascade(self):
        """Test complex cascade with shorthands and longhands."""
        html = """
        <style>
            div { margin: 10px }
            .special { margin-left: 20px }
        </style>
        <div class="special"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        # margin expands to all four, then margin-left overrides
        assert styles.get("margin-top") == "10px"
        assert styles.get("margin-right") == "10px"
        assert styles.get("margin-bottom") == "10px"
        assert styles.get("margin-left") == "20px"

    def test_inline_longhand_overrides_stylesheet_shorthand(self):
        """Test inline longhand overrides stylesheet shorthand."""
        html = """
        <style>
            div { padding: 10px }
        </style>
        <div style='padding-left: 50px'></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "10px"
        assert styles.get("padding-right") == "10px"
        assert styles.get("padding-left") == "50px"  # Overridden by inline

    def test_padding_with_different_units(self):
        """Test padding expansion with different CSS units."""
        html = "<div style='padding: 1em 2rem 10% 20px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("padding-top") == "1em"
        assert styles.get("padding-right") == "2rem"
        assert styles.get("padding-bottom") == "10%"
        assert styles.get("padding-left") == "20px"

    def test_font_shorthand_basic(self):
        """Test basic font shorthand expansion."""
        html = "<div style='font: 16px Arial'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("font-size") == "16px"
        assert styles.get("font-family") == "Arial"

    def test_font_shorthand_with_weight(self):
        """Test font shorthand with weight."""
        html = "<div style='font: bold 14px sans-serif'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("font-weight") == "bold"
        assert styles.get("font-size") == "14px"
        assert styles.get("font-family") == "sans-serif"

    def test_font_shorthand_with_line_height(self):
        """Test font shorthand with size/line-height."""
        html = "<div style='font: 16px/1.5 Georgia'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.raw_styles
        assert styles.get("font-size") == "16px"
        assert styles.get("line-height") == "1.5"
        assert styles.get("font-family") == "Georgia"

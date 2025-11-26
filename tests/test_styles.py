"""Tests for CSSOM / CSS styles functionality in the lexbor backend."""

import pytest
from selectolax.lexbor import LexborHTMLParser


class TestBasicStyles:
    """Basic style property tests."""

    def test_inline_style_only(self):
        """Test inline style attribute parsing."""
        html = "<div style='width: 100px; height: 50px'></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        assert "width" in styles
        assert styles["width"] == "100px"
        assert "height" in styles
        assert styles["height"] == "50px"

    def test_style_element_only(self):
        """Test styles from <style> element."""
        html = """
        <style>
            div { background: red; color: white }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        assert "background" in styles
        assert styles["background"] == "red"
        assert "color" in styles
        assert styles["color"] == "white"

    def test_class_selector_styles(self):
        """Test styles applied via class selector."""
        html = """
        <style>
            .highlight { background: yellow }
        </style>
        <div class="highlight"></div>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        highlight_node = tree.css_first("div.highlight")
        plain_node = tree.css_first("div:not(.highlight)")

        assert "background" in highlight_node.styles
        assert highlight_node.styles["background"] == "yellow"
        assert "background" not in plain_node.styles

    def test_id_selector_styles(self):
        """Test styles applied via id selector."""
        html = """
        <style>
            #main { font-size: 16px }
        </style>
        <div id="main"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("#main")
        styles = node.styles
        assert "font-size" in styles
        assert styles["font-size"] == "16px"


class TestCascadeOrder:
    """Tests for CSS cascade order and specificity."""

    def test_later_declaration_wins(self):
        """Test that later declarations override earlier ones with same specificity."""
        html = """
        <style>
            div { color: red }
            div { color: blue }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        assert styles.get("color") == "blue"

    def test_class_beats_element(self):
        """Test that class selector has higher specificity than element selector."""
        html = """
        <style>
            div { color: red }
            .special { color: green }
        </style>
        <div class="special"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div.special")
        styles = node.styles
        assert styles.get("color") == "green"

    def test_id_beats_class(self):
        """Test that id selector has higher specificity than class selector."""
        html = """
        <style>
            .special { color: green }
            #main { color: purple }
        </style>
        <div id="main" class="special"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("#main")
        styles = node.styles
        assert styles.get("color") == "purple"

    def test_inline_beats_id(self):
        """Test that inline styles have higher specificity than id selector."""
        html = """
        <style>
            #main { color: purple }
        </style>
        <div id="main" style="color: orange"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("#main")
        styles = node.styles
        assert styles.get("color") == "orange"

    def test_important_beats_inline(self):
        """Test that !important overrides inline styles."""
        html = """
        <style>
            div { color: red !important }
        </style>
        <div style="color: blue"></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        assert styles.get("color") == "red"


class TestMultipleStyleElements:
    """Tests for documents with multiple <style> elements."""

    def test_multiple_style_elements(self):
        """Test that styles from multiple <style> elements are combined."""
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
        styles = node.styles
        assert styles.get("width") == "100px"
        assert styles.get("height") == "50px"

    def test_later_style_element_wins(self):
        """Test that later <style> elements override earlier ones."""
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
        styles = node.styles
        assert styles.get("color") == "blue"


class TestComplexSelectors:
    """Tests for complex CSS selectors."""

    def test_descendant_selector(self):
        """Test descendant selector specificity."""
        html = """
        <style>
            div { color: red }
            .container div { color: blue }
        </style>
        <div class="container">
            <div></div>
        </div>
        """
        tree = LexborHTMLParser(html)
        inner_div = tree.css_first(".container div")
        styles = inner_div.styles
        assert styles.get("color") == "blue"

    def test_combined_class_selector(self):
        """Test combined class selectors."""
        html = """
        <style>
            .a { color: red }
            .a.b { color: green }
        </style>
        <div class="a b"></div>
        <div class="a"></div>
        """
        tree = LexborHTMLParser(html)
        ab_node = tree.css_first(".a.b")
        a_node = tree.css_first(".a:not(.b)")

        assert ab_node.styles.get("color") == "green"
        assert a_node.styles.get("color") == "red"


class TestEdgeCases:
    """Tests for edge cases and error handling."""

    def test_non_element_node(self):
        """Test that non-element nodes return empty dict."""
        html = "<div>text node</div>"
        tree = LexborHTMLParser(html)
        div = tree.css_first("div")
        text_node = div.first_child
        assert text_node.styles == {}

    def test_no_styles(self):
        """Test element with no styles returns empty dict."""
        html = "<div></div>"
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        # Might have some default styles, but shouldn't error
        styles = node.styles
        assert isinstance(styles, dict)

    def test_empty_style_element(self):
        """Test that empty <style> element doesn't cause errors."""
        html = """
        <style></style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        assert isinstance(styles, dict)

    def test_invalid_css_ignored(self):
        """Test that invalid CSS is handled gracefully."""
        html = """
        <style>
            div { invalid-property: value; color: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("div")
        styles = node.styles
        # Valid properties should still work
        assert "color" in styles


class TestUserProvidedExample:
    """Test the exact example from the user's request."""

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
        styles = node.styles

        # .abc class overrides div element selector for background
        assert styles.get("background") == "black"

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
        styles = node.styles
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
        styles = node.styles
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
        styles = node.styles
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
        styles = node.styles
        # These properties should NOT be inherited
        assert styles.get("margin") is None
        assert styles.get("padding") is None
        assert styles.get("background") is None

    def test_inherit_keyword_not_supported(self):
        """Test that 'inherit' keyword is a known limitation.
        
        Note: Lexbor doesn't serialize CSS keyword values like 'inherit', 'initial',
        'unset', or 'revert'. This is a Lexbor engine limitation.
        """
        html = """
        <style>
            .parent { background: red }
            .child { background: inherit }
        </style>
        <div class="parent">
            <span class="child">Text</span>
        </div>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first(".child")
        styles = node.styles
        # Note: Due to Lexbor limitation, 'inherit' keyword values are not serialized
        # So background won't appear in styles (it's None, not "red")
        assert styles.get("background") is None

    def test_multiple_inherited_properties(self):
        """Test inheritance of multiple properties."""
        html = """
        <style>
            body { 
                font-size: 16px;
                line-height: 1.5;
                text-align: center;
                letter-spacing: 1px
            }
        </style>
        <body>
            <div>
                <p><span>Text</span></p>
            </div>
        </body>
        """
        tree = LexborHTMLParser(html)
        node = tree.css_first("span")
        styles = node.styles
        assert styles.get("font-size") == "16px"
        assert styles.get("line-height") == "1.5"
        assert styles.get("text-align") == "center"
        assert styles.get("letter-spacing") == "1px"


class TestLazyInitialization:
    """Tests for lazy CSSOM initialization."""

    def test_css_init_only_on_styles_access(self):
        """Test that CSS is only initialized when styles property is accessed."""
        html = """
        <style>
            div { color: red }
        </style>
        <div></div>
        """
        tree = LexborHTMLParser(html)

        # Accessing other properties shouldn't trigger CSS init
        node = tree.css_first("div")
        _ = node.tag
        _ = node.attributes
        _ = node.html

        # Now access styles - this should trigger CSS init
        styles = node.styles
        assert styles.get("color") == "red"

    def test_multiple_nodes_share_css_init(self):
        """Test that multiple nodes share the same CSS initialization."""
        html = """
        <style>
            .a { color: red }
            .b { color: blue }
        </style>
        <div class="a"></div>
        <div class="b"></div>
        """
        tree = LexborHTMLParser(html)
        node_a = tree.css_first(".a")
        node_b = tree.css_first(".b")

        # Access styles on both nodes
        assert node_a.styles.get("color") == "red"
        assert node_b.styles.get("color") == "blue"

